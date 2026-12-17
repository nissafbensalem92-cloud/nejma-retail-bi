<#
.SYNOPSIS
    Builds the NejmaRetail database from the raw files, runs the quality tests and the business questions.
.DESCRIPTION
    Writes one log per step in logs\ and stops at the first error.
    Only the NejmaRetail database is created or changed.
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\scripts\run_all.ps1
#>
param([string]$Server = ".\SQLEXPRESS")
$ErrorActionPreference = "Stop"
$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
Set-Location $root
New-Item -ItemType Directory -Force -Path "logs" | Out-Null
$summary = "logs\run_summary.log"
"Run started: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" | Out-File $summary -Encoding utf8

function Write-Step([string]$line) { Write-Output $line; $line | Out-File $summary -Append -Encoding utf8 }

# -C trust the local certificate, -b stop on error, -I quoted identifiers, -W trim, -f 65001 UTF-8
$common = @("-S", $Server, "-E", "-C", "-b", "-I", "-W", "-s", "|", "-f", "65001")
function Invoke-Step([string]$name) {
    $start = Get-Date
    sqlcmd @common -i "sql\$name.sql" -o "logs\$name.log"
    $code = $LASTEXITCODE
    $secs = [int]((Get-Date) - $start).TotalSeconds
    if ($code -ne 0) { Write-Step "FAILED  $name  (read logs\$name.log)"; exit 1 }
    Write-Step "OK      $name  (${secs}s)"
}

Invoke-Step "00_create_database"
Invoke-Step "01_staging"
try {
    & (Join-Path $PSScriptRoot "load_raw.ps1") -Server $Server | Tee-Object -FilePath "logs\load_raw.log"
    Write-Step "OK      load_raw"
} catch { Write-Step "FAILED  load_raw  ($($_.Exception.Message))"; exit 1 }
foreach ($s in "02_clean", "03_dimensions", "04_facts", "05_mart_views", "06_quality_tests", "07_business_questions", "08_kpi_reference") { Invoke-Step $s }
Write-Step "Run finished: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
