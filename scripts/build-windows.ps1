[CmdletBinding()]
param(
    [string]$ConfigFile = $env:WEBAPP_CONFIG_FILE,
    [string]$BuildDir = $env:BUILD_DIR,
    [string]$Architecture = $env:WEBAPP_WINDOWS_ARCHITECTURE,
    [ValidateSet('Debug', 'Release', 'RelWithDebInfo', 'MinSizeRel')]
    [string]$BuildType = 'Release'
)

$ErrorActionPreference = 'Stop'
if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw 'This script must run on Windows.' }
$RootDir = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if ([string]::IsNullOrWhiteSpace($ConfigFile)) { $ConfigFile = Join-Path $RootDir 'config\app.json' }
if ([string]::IsNullOrWhiteSpace($BuildDir)) { $BuildDir = Join-Path $RootDir 'build-windows' }

function Require-Command([string]$Name) {
    if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
        throw "Required command '$Name' was not found in PATH."
    }
}

function Invoke-Native([string]$Command, [string[]]$Arguments) {
    & $Command @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw ("Command failed with exit code {0}: {1} {2}" -f $LASTEXITCODE, $Command, ($Arguments -join ' '))
    }
}

Require-Command git
Require-Command cmake
Require-Command python

$ChocRevision = (Get-Content (Join-Path $RootDir '.choc-version') -Raw).Trim()
$ChocDir = Join-Path $RootDir 'subprojects\choc'
$ChocHeader = Join-Path $ChocDir 'choc\gui\choc_WebView.h'

$HasChocGitlink = $false
if (Test-Path (Join-Path $RootDir '.git')) {
    $StageEntry = & git -C $RootDir ls-files --stage -- 'subprojects/choc'
    if ($LASTEXITCODE -ne 0) { throw 'Unable to inspect the CHOC gitlink state.' }
    $HasChocGitlink = [bool]($StageEntry -match '^160000\s')
}

if ($HasChocGitlink) {
    Invoke-Native 'git' @('-C', $RootDir, 'submodule', 'sync', '--', 'subprojects/choc')
    Invoke-Native 'git' @('-C', $RootDir, 'submodule', 'update', '--init', '--recursive', '--', 'subprojects/choc')
} elseif (-not (Test-Path (Join-Path $ChocDir '.git')) -and -not (Test-Path $ChocHeader)) {
    Invoke-Native 'git' @('init', $ChocDir)
    Invoke-Native 'git' @('-C', $ChocDir, 'remote', 'add', 'origin', 'https://github.com/Tracktion/choc.git')
}

# Refresh managed checkouts when the pin changes. Leave manually supplied
# headers alone and never run a checkout from inside the parent repository.
if (-not $HasChocGitlink -and (Test-Path (Join-Path $ChocDir '.git'))) {
    $CurrentRevision = & git -C $ChocDir rev-parse --verify --quiet HEAD
    if ($LASTEXITCODE -ne 0 -or $CurrentRevision -ne $ChocRevision) {
        Invoke-Native 'git' @('-C', $ChocDir, 'fetch', '--depth', '1', 'origin', $ChocRevision)
        Invoke-Native 'git' @('-C', $ChocDir, 'checkout', '--detach', $ChocRevision)
    }
}

if (-not (Test-Path $ChocHeader)) { throw "CHOC could not be prepared at $ChocDir" }

Invoke-Native 'python' @('-c', 'import PIL')
$PythonExecutable = (Invoke-Native 'python' @('-c', 'import sys; print(sys.executable)')).Trim()
Invoke-Native 'python' @(
    (Join-Path $RootDir 'tools\configure_app.py'),
    '--root', $RootDir,
    '--config', $ConfigFile,
    '--output', (Join-Path $RootDir 'generated')
)

$Config = Get-Content (Join-Path $RootDir 'generated\config.resolved.json') -Raw | ConvertFrom-Json
if ([string]::IsNullOrWhiteSpace($Architecture)) { $Architecture = $Config.windows.architecture }
if ($Architecture -notin @('x64', 'arm64')) { throw "Windows architecture must be x64 or arm64, got '$Architecture'." }
if ($Config.windows.architecture -ne $Architecture) {
    throw "Configured Windows architecture '$($Config.windows.architecture)' does not match requested build architecture '$Architecture'."
}

$CMakeArchitecture = if ($Architecture -eq 'arm64') { 'ARM64' } else { 'x64' }
Invoke-Native 'cmake' @('-S', $RootDir, '-B', $BuildDir, '-A', $CMakeArchitecture, '-DWEBAPP_USE_GENERATED=ON', "-DWEBAPP_PYTHON_EXECUTABLE=$PythonExecutable")
Invoke-Native 'cmake' @('--build', $BuildDir, '--config', $BuildType, '--parallel')

$Executable = Join-Path $BuildDir "$BuildType\$($Config.app.slug).exe"
if (-not (Test-Path $Executable)) { throw "Expected Windows executable was not created: $Executable" }
Write-Host "Windows build complete: $Executable"
