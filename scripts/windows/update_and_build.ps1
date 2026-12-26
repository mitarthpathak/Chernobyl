# Pull the latest work, import it and build the game as real Windows .exe files
# in this folder, with shortcuts to double-click. Run it from "Update Game.cmd"
# at the top of the repository, or:
#
#   powershell -ExecutionPolicy Bypass -File scripts\windows\update_and_build.ps1 [-NoPull] [-Godot <path>]
#
# What you get (not committed, rebuilt each time):
#   game\build_town\Chernobyl.exe      the town at night (03:00 Foggy, High)
#   game\build\day\ChernobylDay.exe    the town by day (10:00 Clear, Low)
#   "Chernobyl (Night).lnk" and "Chernobyl (Day).lnk" next to this
#   repository's README, and on the Desktop.
# Third person and first person are the same game: V switches between them.

param(
    [switch]$NoPull,
    [string]$Godot = "",
    [string]$Branch = "main"
)

$ErrorActionPreference = "Stop"
$Version = "4.7.2"
$Repo = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
Set-Location $Repo

function Step($text) { Write-Host "`n=== $text" -ForegroundColor Cyan }
function Stop-Here($text) { Write-Host "`nSTOPPED: $text" -ForegroundColor Red; exit 1 }

# --- The game must be closed ----------------------------------------------------
# Windows locks a running .exe and its .pck: the build could not replace them.
$running = Get-Process -Name "Chernobyl", "ChernobylDay" -ErrorAction SilentlyContinue
if ($running) { Stop-Here "the game is still running ($(($running.Name | Sort-Object -Unique) -join ', ')). Close it and start this again." }

# --- Godot -------------------------------------------------------------------
Step "Finding Godot $Version"
if (-not $Godot) { $Godot = $env:GODOT }
if (-not $Godot -or -not (Test-Path $Godot)) {
    $Godot = (Get-ChildItem -Path C:\, D:\ -Recurse -Filter "Godot_v$Version-stable_win64_console.exe" `
        -ErrorAction SilentlyContinue | Select-Object -First 1).FullName
}
if (-not $Godot) {
    Write-Host "Not found: downloading Godot $Version to C:\Godot"
    $zip = Join-Path $env:TEMP "godot_$Version.zip"
    Invoke-WebRequest "https://github.com/godotengine/godot/releases/download/$Version-stable/Godot_v$Version-stable_win64.exe.zip" -OutFile $zip
    Expand-Archive $zip -DestinationPath C:\Godot -Force
    $Godot = "C:\Godot\Godot_v$Version-stable_win64_console.exe"
}
[Environment]::SetEnvironmentVariable("GODOT", $Godot, "User")
Write-Host "Godot: $Godot"

# --- Export templates (needed once to make .exe files) ------------------------
$templates = Join-Path $env:APPDATA "Godot\export_templates\$Version.stable"
if (-not (Test-Path (Join-Path $templates "windows_release_x86_64.exe"))) {
    Step "Downloading Godot's export templates (once, about 1 GB)"
    $tpz = Join-Path $env:TEMP "godot_templates_$Version.zip"
    Invoke-WebRequest "https://github.com/godotengine/godot/releases/download/$Version-stable/Godot_v$Version-stable_export_templates.tpz" -OutFile $tpz
    $unpack = Join-Path $env:TEMP "godot_templates_$Version"
    Expand-Archive $tpz -DestinationPath $unpack -Force
    New-Item -ItemType Directory -Force $templates | Out-Null
    Copy-Item (Join-Path $unpack "templates\*") $templates -Recurse -Force
    Remove-Item $tpz, $unpack -Recurse -Force
}

# --- Pull ----------------------------------------------------------------------
# A merge that somebody left half done is theirs to finish; Godot cannot read
# files with conflict marks in them either.
if (Test-Path (git rev-parse --git-path MERGE_HEAD)) { Stop-Here "a merge is still open in this folder. Finish it (git commit) or drop it (git merge --abort), then start this again." }
if (-not $NoPull) {
    Step "Getting the latest work ($Branch)"
    # Godot rewrites line endings in some files; those changes would block the pull.
    git diff --name-only | ForEach-Object {
        git diff --ignore-cr-at-eol --quiet -- $_
        if ($LASTEXITCODE -eq 0) { git checkout -- $_ }
    }
    # --no-rebase: on a branch with commits of its own, plain "git pull" refuses to choose
    git pull --no-rebase --no-edit origin $Branch
    if ($LASTEXITCODE -ne 0) {
        $both = git diff --name-only --diff-filter=U
        if ($both) {
            git merge --abort
            Stop-Here "nothing was updated. Your branch and $Branch both changed:`n  $($both -join "`n  ")`nYour own work is as it was. Merge these by hand, then start this again."
        }
        Write-Host "Pull failed, so the game was NOT updated. If it says local changes would be overwritten, run:" -ForegroundColor Yellow
        Write-Host '  git stash push -u -m "before-pull"' -ForegroundColor Yellow
        Write-Host "and start this again." -ForegroundColor Yellow
        exit 1
    }
    git lfs pull
    if ($LASTEXITCODE -ne 0) { Stop-Here "git lfs pull failed: models and textures are missing." }
}
$on = git rev-parse --abbrev-ref HEAD
$commit = git log -1 --format="%h  %cd  %s" --date=short
Write-Host "Building: $commit"
if ($on -ne $Branch) { Write-Host "Note: this folder is on '$on', not on '$Branch'." -ForegroundColor Yellow }

# --- Import --------------------------------------------------------------------
Step "Importing (this takes a few minutes the first time)"
& $Godot --headless --path game --import
python projects/03-town/godot_imports.py
& $Godot --headless --path game --import

# --- Build ---------------------------------------------------------------------
$builds = @(
    @{ Preset = "Chernobyl Town"; Exe = "game\build_town\Chernobyl.exe"; Name = "Chernobyl (Night)" },
    @{ Preset = "Chernobyl Day";  Exe = "game\build\day\ChernobylDay.exe"; Name = "Chernobyl (Day)" }
)
$shell = New-Object -ComObject WScript.Shell
$desktop = [Environment]::GetFolderPath("Desktop")
foreach ($b in $builds) {
    Step "Building $($b.Name)"
    $exe = Join-Path $Repo $b.Exe
    New-Item -ItemType Directory -Force (Split-Path $exe) | Out-Null
    # Take the old build away first. If it stayed, a failed build would look like
    # a good one and the shortcut would go on opening the old game.
    $pck = [IO.Path]::ChangeExtension($exe, ".pck")
    foreach ($old in @($exe, $pck)) {
        if (Test-Path $old) {
            try { Remove-Item $old -Force } catch { Stop-Here "cannot replace $old. Is the game open?" }
        }
    }
    & $Godot --headless --path game --export-release $b.Preset $exe
    $code = $LASTEXITCODE
    if (-not (Test-Path $exe) -or -not (Test-Path $pck)) {
        Stop-Here "$($b.Name) was not built (Godot's exit code: $code). The reason is in the lines above."
    }
    foreach ($dir in @($Repo, $desktop)) {
        $lnk = $shell.CreateShortcut((Join-Path $dir "$($b.Name).lnk"))
        $lnk.TargetPath = $exe
        $lnk.WorkingDirectory = Split-Path $exe
        $lnk.Save()
    }
}

# --- Tidy: shortcuts and .exe files from builds under an earlier name -----------
# Anything this script made before that is no longer one of $builds: a shortcut
# pointing into game\build*, or a .exe/.pck left beside the current builds.
$current = $builds | ForEach-Object { Join-Path $Repo $_.Exe }
$names = $builds | ForEach-Object { "$($_.Name).lnk" }
foreach ($dir in @($Repo, $desktop)) {
    Get-ChildItem -Path $dir -Filter "*.lnk" -ErrorAction SilentlyContinue | ForEach-Object {
        if ($names -contains $_.Name) { return }
        $target = $shell.CreateShortcut($_.FullName).TargetPath
        if ($target -and $target.StartsWith((Join-Path $Repo "game\build"), [StringComparison]::OrdinalIgnoreCase)) {
            Write-Host "Removing old shortcut: $($_.FullName)"
            Remove-Item $_.FullName -Force
        }
    }
}
foreach ($exe in $current) {
    $keep = [IO.Path]::GetFileNameWithoutExtension($exe)
    Get-ChildItem -Path (Split-Path $exe) -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Extension -in ".exe", ".pck" -and $_.BaseName -ne $keep } |
        ForEach-Object { Write-Host "Removing old build: $($_.FullName)"; Remove-Item $_.FullName -Force }
}

Step "Done"
Write-Host "Built from: $commit"
Write-Host "Double-click 'Chernobyl (Night)' or 'Chernobyl (Day)' in $Repo or on the Desktop."
Write-Host "In the game: V = first person / third person, F4 = time and weather."
