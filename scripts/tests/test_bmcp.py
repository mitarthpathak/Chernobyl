"""Tests for scripts/bmcp.py, the command-line MCP client.

    python3 -m unittest discover -s scripts/tests -v

The command-line checks need no Blender: a mistake must be reported before
Blender is started, so they also prove nothing was started (blender-up.sh
would create its lock file in BLENDER_STATE_DIR). The live checks run only
when a Blender is already listening (scripts/blender-up.sh) and are skipped
otherwise.
"""

from __future__ import annotations

import os
import socket
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BMCP = ROOT / "scripts" / "bmcp.py"
PORT = int(os.environ.get("BLENDER_PORT", "9876"))


def blender_listening() -> bool:
    try:
        with socket.create_connection(("127.0.0.1", PORT), timeout=0.5):
            return True
    except OSError:
        return False


class CommandLineMistakes(unittest.TestCase):
    """Bad input: exit status 2, a plain message, and Blender never started."""

    def setUp(self) -> None:
        self.state = tempfile.TemporaryDirectory()
        self.addCleanup(self.state.cleanup)

    def bmcp(self, *args: str, stdin: str = "") -> subprocess.CompletedProcess:
        env = dict(os.environ, BLENDER_STATE_DIR=self.state.name)
        started = time.monotonic()
        result = subprocess.run([str(BMCP), *args], input=stdin, capture_output=True, text=True,
                                env=env, timeout=120)
        result.seconds = time.monotonic() - started
        return result

    def assertMistake(self, result: subprocess.CompletedProcess, message: str) -> None:
        self.assertEqual(result.returncode, 2, result.stderr)
        self.assertIn(message, result.stderr)
        self.assertNotIn("MCP server failed", result.stderr)
        self.assertEqual(result.stdout, "")
        self.assertEqual(os.listdir(self.state.name), [], "blender-up.sh ran")

    def test_missing_script(self) -> None:
        result = self.bmcp("code", "/no/such/dir/script.py")
        self.assertMistake(result, "no such file: /no/such/dir/script.py")

    def test_script_is_a_directory(self) -> None:
        result = self.bmcp("code", str(ROOT / "scripts"))
        self.assertMistake(result, f"not a file: {ROOT / 'scripts'}")

    def test_arguments_not_json(self) -> None:
        self.assertMistake(self.bmcp("call", "get_scene_info", "{bad"), "not valid JSON")

    def test_arguments_not_an_object(self) -> None:
        for text in ("[1, 2]", "null", "3", '"code"'):
            with self.subTest(arguments=text):
                self.assertMistake(self.bmcp("call", "get_scene_info", text), "must be a JSON object")

    def test_look_arguments_checked_too(self) -> None:
        self.assertMistake(self.bmcp("look", "[]"), "must be a JSON object")

    def test_no_command(self) -> None:
        result = self.bmcp()
        self.assertEqual(result.returncode, 2)
        self.assertIn("usage:", result.stderr)
        self.assertEqual(os.listdir(self.state.name), [])

    def test_mistakes_are_quick(self) -> None:
        # The point of checking first: no 20-second Blender start for a typo.
        self.assertLess(self.bmcp("code", "/no/such/file.py").seconds, 10)


@unittest.skipUnless(blender_listening(), f"no Blender listening on port {PORT} (run scripts/blender-up.sh)")
class LiveBlender(unittest.TestCase):
    """The same client against the running Blender."""

    def bmcp(self, *args: str, stdin: str = "") -> subprocess.CompletedProcess:
        return subprocess.run([str(BMCP), *args], input=stdin, capture_output=True, text=True, timeout=180)

    def test_scene_info(self) -> None:
        result = self.bmcp("call", "get_scene_info")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Scene", result.stdout)

    def test_code_from_file_sets_dunder_file(self) -> None:
        with tempfile.NamedTemporaryFile("w", suffix=".py", delete=False) as script:
            script.write("print('ran', __file__)\n")
        self.addCleanup(os.unlink, script.name)
        result = self.bmcp("code", script.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(f"ran {os.path.realpath(script.name)}", result.stdout)

    def test_code_from_stdin(self) -> None:
        result = self.bmcp("code", "-", stdin="print(6 * 7)\n")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("42", result.stdout)

    def test_look_saves_a_png(self) -> None:
        with tempfile.TemporaryDirectory() as out:
            result = self.bmcp("--out", f"{out}/view", "look")
            self.assertEqual(result.returncode, 0, result.stderr)
            saved = Path(out) / "view.png"
            self.assertTrue(saved.is_file(), result.stdout)
            self.assertEqual(saved.read_bytes()[:8], b"\x89PNG\r\n\x1a\n")


if __name__ == "__main__":
    unittest.main()
