param(
    [string]$Iverilog = 'iverilog',
    [string]$Vvp = 'vvp',
    [string]$Python = 'py',
    [string]$RtlRoot = (Split-Path -Parent $PSScriptRoot),
    [switch]$RealUart
)
$ErrorActionPreference = 'Stop'
$script = Join-Path $PSScriptRoot 'tools/run_isa20_tests.py'
$argsList = @($script, '--rtl-root', $RtlRoot, '--iverilog', $Iverilog, '--vvp', $Vvp)
if ($RealUart) { $argsList += '--real-uart' }
& $Python @argsList
if ($LASTEXITCODE -ne 0) { throw "ISA20 tests failed (exit $LASTEXITCODE). Inspect logs." }
