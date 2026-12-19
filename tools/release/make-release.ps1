<#
Roguelike: builds the zip sent to beta testers.

    powershell -ExecutionPolicy Bypass -File tools/release/make-release.ps1

What it does:
  - Builds from the last commit (HEAD), never from uncommitted files, so
    the zip is exactly what's in git. It stops if tracked files that ship
    have uncommitted changes (for example the temporary Gauge test hook),
    unless -AllowDirty.
  - Only builds from the roguelike branch, unless -AnyBranch.
  - Names the zip after Scripts/Roguelike/Version.lua:
        tools/release/out/Simply-Love-Roguelike-beta-<number>.zip
    with one folder inside, "Simply Love Roguelike", ready to unzip into
    ITGmania's Themes folder.
  - Leaves out what players don't need: tests, tools, design docs, the VS
    Code settings and CLAUDE.md. Simply Love's README.md and LICENSE stay
    (the theme is GPL-3.0; the source is on GitHub).
  - Adds ROGUELIKE-BETA-README.md from tools/release/README-BETA.md, with
    the build's name, number and commit filled in.
  - Checks the zip: the version file is there, nothing left out slipped in,
    and no temporary test files.

Raise the version in Scripts/Roguelike/Version.lua and commit before each
build. Nothing is uploaded: sending the zip is up to you.
#>

param(
	[string]$OutDir,
	[switch]$AllowDirty,
	[switch]$AnyBranch,
	[switch]$Force
)

$ErrorActionPreference = "Stop"

$root = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
if (-not $OutDir) { $OutDir = Join-Path $PSScriptRoot "out" }
$folderName = "Simply Love Roguelike"

# paths inside the theme that don't ship
$excluded = @("tests", "tools", "docs", ".vscode", "CLAUDE.md", ".gitattributes", ".gitignore", ".git-blame-ignore-revs")

function Invoke-Git {
	param([string[]]$GitArgs)
	$out = & git -C $root @GitArgs
	if ($LASTEXITCODE -ne 0) { throw "git $($GitArgs -join ' ') failed" }
	return $out
}

# --- branch -------------------------------------------------------------

$branch = (Invoke-Git @("rev-parse", "--abbrev-ref", "HEAD")) | Select-Object -First 1
if ($branch -ne "roguelike" -and -not $AnyBranch) {
	throw "On branch '$branch'. Releases come from the roguelike branch (or pass -AnyBranch)."
}

# --- uncommitted changes --------------------------------------------------

$pathspecs = @("--", ".") + ($excluded | ForEach-Object { ":(exclude)$_" })
$dirty = Invoke-Git (@("status", "--porcelain", "--untracked-files=no") + $pathspecs)
if ($dirty) {
	Write-Host "Tracked files that ship have uncommitted changes:" -ForegroundColor Yellow
	$dirty | ForEach-Object { Write-Host "  $_" }
	if (-not $AllowDirty) {
		throw "Commit or undo them first (the zip is built from the last commit, so they wouldn't be in it). Pass -AllowDirty to build anyway."
	}
}
$untracked = Invoke-Git (@("ls-files", "--others", "--exclude-standard") + $pathspecs)
if ($untracked) {
	Write-Host "Untracked files, not in the zip:" -ForegroundColor Yellow
	$untracked | ForEach-Object { Write-Host "  $_" }
}

# --- version --------------------------------------------------------------

$versionFile = Join-Path $root "Scripts\Roguelike\Version.lua"
$versionText = [System.IO.File]::ReadAllText($versionFile)
$nameMatch = [regex]::Match($versionText, 'name\s*=\s*"([^"]+)"')
$numberMatch = [regex]::Match($versionText, 'number\s*=\s*"(\d+\.\d+\.\d+)"')
if (-not $nameMatch.Success -or -not $numberMatch.Success) {
	throw "Couldn't read name and number from Scripts/Roguelike/Version.lua"
}
$versionName = $nameMatch.Groups[1].Value
$versionNumber = $numberMatch.Groups[1].Value
$commit = (Invoke-Git @("rev-parse", "--short", "HEAD")) | Select-Object -First 1
$commitDate = (Invoke-Git @("log", "-1", "--format=%cs", "HEAD")) | Select-Object -First 1

# --- build ----------------------------------------------------------------

New-Item -ItemType Directory -Force $OutDir | Out-Null
$zipPath = Join-Path $OutDir "Simply-Love-Roguelike-beta-$versionNumber.zip"
if ((Test-Path $zipPath) -and -not $Force) {
	throw "$zipPath already exists. Raise the version in Scripts/Roguelike/Version.lua, or pass -Force to replace it."
}
if (Test-Path $zipPath) { Remove-Item $zipPath -Force -Confirm:$false }

Write-Host "Building $versionName ($versionNumber) from $commit ..."
Invoke-Git (@("archive", "--format=zip", "--prefix=$folderName/", "-o", $zipPath, "HEAD") + $pathspecs) | Out-Null

# the testers' readme, with this build filled in
$readmeSource = Join-Path $PSScriptRoot "README-BETA.md"
$readme = [System.IO.File]::ReadAllText($readmeSource, [System.Text.Encoding]::UTF8)
$readme = $readme.Replace("{{VERSION_NAME}}", $versionName).Replace("{{VERSION_NUMBER}}", $versionNumber)
$readme = $readme.Replace("{{COMMIT}}", $commit).Replace("{{DATE}}", $commitDate)
if ($readme.Contains("TODO-FEEDBACK")) {
	throw "tools/release/README-BETA.md still says TODO-FEEDBACK: fill in where testers send reports, and commit it."
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Update)
try {
	$entry = $zip.CreateEntry("$folderName/ROGUELIKE-BETA-README.md")
	$writer = New-Object System.IO.StreamWriter($entry.Open(), (New-Object System.Text.UTF8Encoding($false)))
	try { $writer.Write($readme) } finally { $writer.Dispose() }
} finally {
	$zip.Dispose()
}

# --- check ----------------------------------------------------------------

$zip = [System.IO.Compression.ZipFile]::OpenRead($zipPath)
try {
	$names = @($zip.Entries | ForEach-Object { $_.FullName })
} finally {
	$zip.Dispose()
}
$problems = @()
foreach ($required in @("Scripts/Roguelike/Version.lua", "ThemeInfo.ini", "metrics.ini", "LICENSE", "ROGUELIKE-BETA-README.md")) {
	if ($names -notcontains "$folderName/$required") { $problems += "missing $required" }
}
foreach ($name in $names) {
	if (-not $name.StartsWith("$folderName/")) { $problems += "outside the theme folder: $name" }
	foreach ($ex in $excluded) {
		if ($name -eq "$folderName/$ex" -or $name.StartsWith("$folderName/$ex/")) { $problems += "should be left out: $name" }
	}
	if ($name -match "GaugeTest") { $problems += "temporary test file: $name" }
}
if ($problems.Count -gt 0) {
	Remove-Item $zipPath -Force -Confirm:$false
	$problems | Select-Object -First 20 | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
	throw "The zip failed its checks and was deleted."
}

$sizeMB = [math]::Round((Get-Item $zipPath).Length / 1MB, 1)
Write-Host ""
Write-Host "Built $zipPath" -ForegroundColor Green
Write-Host "  $versionName ($versionNumber), commit $commit, $($names.Count) entries, $sizeMB MB"
Write-Host "  Testers unzip it into ITGmania's Themes folder and pick '$folderName' in Options > System Options > Theme."
