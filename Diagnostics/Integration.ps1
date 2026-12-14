# Shared result bridge between standalone diagnostics and Main.ps1.
# Main.ps1 sets PCDIAGNOSTICS_RESULT_FILE to a unique temporary JSON path
# before launching a diagnostic. When run on its own, this helper does nothing.

function Write-PCDiagnosticsResult {
    param(
        [Parameter(Mandatory=$true)][string]$Name,
        [Parameter(Mandatory=$true)][ValidateSet('PASS','FAIL','NOT APPLICABLE','INCOMPLETE')][string]$Status,
        [string]$Details = ''
    )

    $resultPath = $env:PCDIAGNOSTICS_RESULT_FILE
    if ([string]::IsNullOrWhiteSpace($resultPath)) { return }

    try {
        $record = [PSCustomObject]@{
            Name = $Name
            Status = $Status
            Details = $Details
            DateTime = (Get-Date).ToString('yyyy-MM-dd hh:mm:ss tt')
            Computer = $env:COMPUTERNAME
        }
        $parent = Split-Path -Parent $resultPath
        if ($parent -and -not (Test-Path $parent)) {
            New-Item -ItemType Directory -Path $parent -Force | Out-Null
        }
        $record | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $resultPath -Encoding UTF8
    }
    catch {
        # Reporting must never interrupt a diagnostic test.
    }
}
