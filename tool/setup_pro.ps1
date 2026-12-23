# Setup private Pro overlay
param(
    [string]$ProRepo = ""
)

$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
if ([string]::IsNullOrWhiteSpace($ProRepo)) {
    $ProRepo = Join-Path (Split-Path $repoRoot -Parent) "arsiran-draw-pro"
}
if (-not (Test-Path $ProRepo)) {
    throw "Private Pro repository not found: $ProRepo"
}
$ProRepo = (Resolve-Path $ProRepo).Path

# lib/pro: a junction keeps Pro source edits live without copying.
$libLink = Join-Path $repoRoot "lib\pro"
$libTarget = Join-Path $ProRepo "lib"
if (-not (Test-Path $libTarget)) {
    throw "Missing Pro lib target: $libTarget"
}
if (Test-Path $libLink) {
    $item = Get-Item -LiteralPath $libLink -Force
    $isLink = ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0
    if (-not $isLink) {
        throw "Refusing to replace non-link path: $libLink"
    }
    Remove-Item -LiteralPath $libLink -Force
}
New-Item -ItemType Directory -Path (Split-Path $libLink -Parent) -Force | Out-Null
try {
    cmd /c mklink /J "$libLink" "$libTarget" | Out-Null
} catch {
    Write-Warning "Junction creation failed; copying Pro lib files to ${libLink}. Re-run after pulling Pro changes."
    New-Item -ItemType Directory -Path $libLink -Force | Out-Null
    Copy-Item -Path (Join-Path $libTarget "*") -Destination $libLink -Recurse -Force
}

# test/pro: real copied directory so `flutter test` recursively discovers the
# private Pro tests (it does not follow junctions/symlinks by default).
$testLink = Join-Path $repoRoot "test\pro"
$testTarget = Join-Path $ProRepo "test"
if (-not (Test-Path $testTarget)) {
    throw "Missing Pro test target: $testTarget"
}
if (Test-Path $testLink) {
    $item = Get-Item -LiteralPath $testLink -Force
    $isLink = ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0
    if ($isLink) {
        Remove-Item -LiteralPath $testLink -Force
    } else {
        Get-ChildItem -LiteralPath $testLink -Filter "*.dart" -File | Remove-Item -Force
    }
}
New-Item -ItemType Directory -Path $testLink -Force | Out-Null
Copy-Item -Path (Join-Path $testTarget "*.dart") -Destination $testLink -Force

# Switch the public bridge from lib/pro_stub to the private overlay and hide
# the local edit from Git so the committed default stays false.
$bridge = Join-Path $repoRoot "lib\pro_bridge\pro_api.dart"
if (-not (Test-Path $bridge)) {
    throw "Missing Pro bridge file: $bridge"
}
$bridgeText = [IO.File]::ReadAllText($bridge)
$bridgeText = $bridgeText.Replace("export '../pro_stub/", "export '../pro/")
$bridgeText = $bridgeText.Replace('const bool arsiranProPackage = false;', 'const bool arsiranProPackage = true;')
if ($bridgeText -notmatch 'const bool arsiranProPackage = true;' -or $bridgeText -notmatch "export '../pro/") {
    throw "Could not enable the Pro bridge in $bridge"
}
[IO.File]::WriteAllText($bridge, $bridgeText)
if (Get-Command git -ErrorAction SilentlyContinue) {
    $inside = & git -C $repoRoot rev-parse --is-inside-work-tree 2>$null
    if ($LASTEXITCODE -eq 0 -and "$inside".Trim() -eq "true") {
        & git -C $repoRoot update-index --skip-worktree -- lib/pro_bridge/pro_api.dart | Out-Null
    }
}

Write-Host "Pro overlay ready from $ProRepo"
Write-Host "  lib/pro  -> $RepoRoot\lib\pro (junction to $ProRepo\lib)"
Write-Host "  test/pro <- $ProRepo\test (copied)"
Write-Host "  lib/pro_bridge/pro_api.dart -> private Pro modules (local, skip-worktree)"
