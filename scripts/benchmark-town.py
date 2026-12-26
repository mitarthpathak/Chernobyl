#!/usr/bin/env python3
"""Compare two imported Linux projects using the same Godot cameras.

Run from the branch with the tools. The baseline needs only its original
game/ folder and a Godot import. Logs and JSON stay under .scratch.

    python3 scripts/benchmark-town.py --baseline ../old-town
    python3 scripts/benchmark-town.py --baseline ../old-town --fresh
    python3 scripts/benchmark-town.py --baseline ../old-town --quality high --preset 0300_foggy
"""

import argparse
import json
import os
from pathlib import Path
import re
import statistics
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
VIEWS = ("front_door", "junction", "ashgrove_west", "mill_road", "mill_yard")
WEST = ("market_square", "high_path", "garden_lane", "rail_crane")


def measurements(output, timing, mode, quality="low", preset="1000_clear"):
    if re.search(r"^(?:(?:SCRIPT|SHADER) )?ERROR:", output, re.MULTILINE):
        raise ValueError("Godot reported an error")
    if "town ready:" not in output or f"look: {preset}, quality {quality}," not in output:
        raise ValueError(f"Expected the town at {preset} on {quality.title()}")
    startup = re.search(r"^LOAD +([0-9]+) ms +[0-9]+ +Ready", output, re.MULTILINE)
    peak = re.search(r"Maximum resident set size \(kbytes\):\s*(\d+)", timing)
    if not startup or not peak:
        raise ValueError("Missing --load-times or GNU time data")
    summary = {"ready_ms": int(startup[1]), "peak_rss_MiB": int(peak[1]) / 1024}
    if mode == "head":
        if "STEADY nodes=" not in output:
            raise ValueError("The 120-frame sample did not finish")
        return summary, {}
    first = re.search(r"^FIRST_DRAW (\d+) ms", output, re.MULTILINE)
    clear = re.search(r"^CLEAR_DRAW (\d+) ms", output, re.MULTILINE)
    if not first or not clear or not int(startup[1]) <= int(first[1]) <= int(clear[1]):
        raise ValueError("Missing or out-of-order spawn frame")
    summary["first_draw_ms"] = int(first[1])
    summary["clear_draw_ms"] = int(clear[1])
    views = {}
    expected = VIEWS + WEST if mode == "extra" else VIEWS
    sizes = re.findall(r"^Viewport (.*)$", output, re.MULTILINE)
    if sizes != ["(960, 540)"] * len(expected):
        raise ValueError(f"Unexpected viewport sizes: {sizes}")
    samples = re.findall(r"^SAMPLE (\w+) (.+)$", output, re.MULTILINE)
    if tuple(name for name, _ in samples) != expected:
        raise ValueError(f"Missing or repeated camera in {expected}")
    for view, data in samples:
        views[view] = {k: float(v) for k, v in re.findall(r"(\w+)=([0-9.]+)", data)}
        if views[view]["FPS"] <= 0 or views[view]["draws"] <= 0:
            raise ValueError(f"Empty frame at {view}")
    # Equal frame counts per view. Sum elapsed times across the five originals.
    summary["five_view_FPS"] = statistics.harmonic_mean(views[v]["FPS"] for v in VIEWS)
    summary["video_MiB"] = max(v["video_MiB"] for v in views.values())
    return summary, views


def run(project, stem, mode, env, quality="low", preset="1000_clear"):
    script = "arrival.gd" if mode == "head" else "town_bench.gd"
    flags = ["--headless"] if mode == "head" else [
        "--audio-driver", "Dummy", "--resolution", "960x540",
        "--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3",
    ]
    # Start the timer inside the lock to exclude queued rendering work.
    cmd = [
        "flock", "/tmp/godot.lock", env.get("GNU_TIME", "/usr/bin/time"),
        "-v", "-o", str(stem.with_suffix(".time")), env.get("GODOT", "godot"),
        "--path", str(project / "game"), *flags,
        "--script", str(ROOT / "game/tools" / script), "--",
        "--world=town", f"--preset={preset}", "--no-title", f"--quality={quality}", "--load-times",
    ]
    if mode != "head":
        # --no-title would normally also skip the loading screen.
        cmd.append("--loading-screen")
    if mode == "extra":
        cmd.append("--extra=" + ",".join(WEST))
    log = stem.with_suffix(".log")
    print(stem.name, flush=True)
    with log.open("w") as stream:
        subprocess.run(cmd, env=env, check=True, stdout=stream, stderr=subprocess.STDOUT)
    summary, views = measurements(
        log.read_text(), stem.with_suffix(".time").read_text(), mode, quality, preset
    )
    print("  ", {key: round(value, 2) for key, value in summary.items()}, flush=True)
    return {"summary": summary, "views": views}


def main():
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("--baseline", type=Path, help="root of an imported second checkout")
    parser.add_argument("--runs", type=int, default=3)
    parser.add_argument(
        "--quality", default="low", choices=("low", "medium", "high", "ultra"),
        help="apply the same graphics preset to both revisions (default Low)",
    )
    hours = sorted(path.stem.split("_")[0] for path in (ROOT / "game/presets").glob("*_clear.tres"))
    parser.add_argument(
        "--preset", default="1000_clear", metavar="HHMM_WEATHER",
        choices=[f"{hour}_{weather}" for hour in hours for weather in ("clear", "normal", "hazy", "foggy")],
        help="use the same time and weather on both revisions (default 1000_clear)",
    )
    parser.add_argument("--fresh", action="store_true", help="empty game user data for each run")
    parser.add_argument("--extra", action="store_true", help="also measure four new locations")
    parser.add_argument("--out", type=Path, default=ROOT / ".scratch/bench")
    args = parser.parse_args()
    if args.runs < 1:
        parser.error("--runs must be positive")
    projects = [("after", ROOT)]
    if args.baseline:
        projects.insert(0, ("before", args.baseline.resolve()))
    for _, project in projects:
        if not (project / "game/.godot/global_script_class_cache.cfg").is_file():
            parser.error(f"Import {project / 'game'} in Godot 4.7.2 first")
    root = args.out.resolve()
    root.mkdir(exist_ok=True, parents=True)
    label = "fresh" if args.fresh else "repeat"
    if args.quality != "low":
        label += "-" + args.quality
    if args.preset != "1000_clear":
        label += "-" + args.preset
    results = {}
    # Separate the two game caches and leave saved user settings alone. The
    # OS page cache and graphics driver cache stay shared on this machine.
    with tempfile.TemporaryDirectory(dir=root) as cache:
        def sample(name, project, tag, mode):
            with tempfile.TemporaryDirectory(dir=cache) as empty:
                data = empty if args.fresh else str(Path(cache) / name)
                env = dict(os.environ, LC_ALL="C", XDG_DATA_HOME=data)
                return run(
                    project, root / f"{label}-{tag}", mode, env, args.quality, args.preset
                )

        if not args.fresh:
            for name, project in projects:
                sample(name, project, f"{name}-warmup", "bench")
        for i in range(1, args.runs + 1):
            order = projects if i % 2 else reversed(projects)
            for name, project in order:
                for mode in ("head", "bench"):
                    key = f"{name}-{mode}"
                    row = sample(name, project, f"{key}-{i}", mode)
                    results.setdefault(key, []).append(row)
        if args.extra:
            results["extra"] = [sample("after", ROOT, "extra", "extra")]
    (root / f"{label}.json").write_text(json.dumps(results, indent=2) + "\n")
    for key, rows in results.items():
        print(key, "median")
        for column in rows[0]["summary"]:
            value = statistics.median(row["summary"][column] for row in rows)
            print(f"  {column:<20} {value:8.2f}")


if __name__ == "__main__":
    main()
