# Invoke from any directory. The compiled game goes into dist, separate from the playable copy.
[CmdletBinding()]
param(
    [string]$Godot = $env:GODOT_BIN,
    [switch]$RebuildCabin,
    [switch]$RebuildRoad,
    [switch]$TestOnly
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -LiteralPath $PSScriptRoot
$game = Join-Path $root 'game'
if (-not $Godot) {
    $command = Get-Command godot, godot4 -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command) { $Godot = $command.Source }
}
if (-not $Godot -or -not (Test-Path -LiteralPath $Godot -PathType Leaf)) {
    throw 'Provide the Godot 4.5.1 console executable with -Godot or set GODOT_BIN.'
}
$Godot = (Resolve-Path -LiteralPath $Godot).Path
function Invoke-CheckedProgram {
    param([string]$Program, [string[]]$Arguments)
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Program returned exit code $LASTEXITCODE" }
}
Push-Location -LiteralPath $root
try {
    if ($RebuildCabin) {
        Invoke-CheckedProgram 'blender' @('--background','--factory-startup','--python-exit-code','1','--python','source/cabin.py')
        Invoke-CheckedProgram 'blender' @('--background','--factory-startup','--python-exit-code','1','--python','source/traffic.py')
    }
    if ($RebuildRoad) { Invoke-CheckedProgram 'python' @('source/coast.py') }
    if (-not $TestOnly -or $RebuildRoad -or $RebuildCabin) {
        Invoke-CheckedProgram $Godot @('--headless','--path',$game,'--import')
        if ($RebuildCabin) {
            Invoke-CheckedProgram 'python' @('source/import_flags.py')
            Invoke-CheckedProgram $Godot @('--headless','--path',$game,'--import')
        }
    }
    Invoke-CheckedProgram $Godot @('--headless','--path',$game,'--script','res://scripts/verify.gd')
    Invoke-CheckedProgram $Godot @('--headless','--path',$game,'--script','res://scripts/manual_test.gd')
    Invoke-CheckedProgram $Godot @('--headless','--path',$game,'--script',(Join-Path $PSScriptRoot 'driving_test.gd'))
    if (-not $TestOnly) {
        $out = Join-Path $root 'dist'
        New-Item -Path $out -ItemType Directory -Force | Out-Null
        $binary = Join-Path $out 'Sunset Run.exe'
        Invoke-CheckedProgram $Godot @('--headless','--path',$game,'--export-release','Windows Desktop',$binary)
        Get-FileHash -LiteralPath $binary -Algorithm SHA256
    }
} finally {
    Pop-Location
}
