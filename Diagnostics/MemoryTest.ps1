
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

[System.Windows.Forms.Application]::EnableVisualStyles()

# ============================================================
# Memory Diagnostics v1.0
# Read-only RAM information + optional Windows Memory Diagnostic
# ============================================================

# Main application integration bridge (safe when run standalone).
. (Join-Path $PSScriptRoot 'Integration.ps1')
$script:PCDiagnosticsName = 'Memory'

$script:Form = New-Object System.Windows.Forms.Form
$script:Form.Text = "Memory Diagnostics"
$script:Form.Size = New-Object System.Drawing.Size(850,680)
$script:Form.MinimumSize = New-Object System.Drawing.Size(850,680)
$script:Form.StartPosition = "CenterScreen"
$script:Form.BackColor = [System.Drawing.Color]::FromArgb(22,27,36)
$script:Form.ForeColor = [System.Drawing.Color]::White
$script:Form.Font = New-Object System.Drawing.Font("Segoe UI",10)

$script:MemoryModules = @()
$script:ComputerMemory = $null

function New-Label {
    param($Text,$X,$Y,$W=700,$H=30,$Size=10,$Color="White")

    $l = New-Object System.Windows.Forms.Label
    $l.Text = $Text
    $l.Location = New-Object System.Drawing.Point($X,$Y)
    $l.Size = New-Object System.Drawing.Size($W,$H)
    $l.ForeColor = [System.Drawing.Color]::$Color
    $l.Font = New-Object System.Drawing.Font("Segoe UI",$Size)
    return $l
}

function New-Button {
    param($Text,$X,$Y,$W,$H,$Action)

    $b = New-Object System.Windows.Forms.Button
    $b.Text = $Text
    $b.Location = New-Object System.Drawing.Point($X,$Y)
    $b.Size = New-Object System.Drawing.Size($W,$H)
    $b.FlatStyle = "Flat"
    $b.FlatAppearance.BorderSize = 0
    $b.BackColor = [System.Drawing.Color]::FromArgb(48,105,170)
    $b.ForeColor = [System.Drawing.Color]::White
    $b.Font = New-Object System.Drawing.Font("Segoe UI",10)
    $b.Cursor = "Hand"
    $b.Add_Click($Action)
    return $b
}

function Get-MemoryData {
    $script:MemoryModules = @()
    $script:ComputerMemory = $null

    try {
        $script:ComputerMemory = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
    }
    catch {}

    try {
        $script:MemoryModules = @(
            Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop
        )
    }
    catch {}
}

function Get-TotalMemoryGB {
    if ($script:ComputerMemory -and $script:ComputerMemory.TotalPhysicalMemory) {
        return [math]::Round(
            $script:ComputerMemory.TotalPhysicalMemory / 1GB,2
        )
    }

    if ($script:MemoryModules.Count -gt 0) {
        $total = ($script:MemoryModules | Measure-Object Capacity -Sum).Sum
        return [math]::Round($total / 1GB,2)
    }

    return $null
}

function Show-Home {
    $script:Form.Controls.Clear()

    $script:Form.Controls.Add((New-Label "Memory Diagnostics" 30 25 750 45 24))
    $script:Form.Controls.Add((New-Label "Check your computer's RAM and memory information." 32 75 750 30 11 "Silver"))

    $script:Form.Controls.Add((New-Button "Quick Check" 55 145 220 65 {
        Run-Quick
    }))

    $script:Form.Controls.Add((New-Button "Guided Check" 310 145 220 65 {
        Run-Guided
    }))

    $script:Form.Controls.Add((New-Button "Advanced Diagnostics" 565 145 220 65 {
        Run-Advanced
    }))

    $script:Form.Controls.Add((New-Label "Windows Memory Diagnostic" 55 260 700 35 15))

    $script:Form.Controls.Add((New-Label "Run Microsoft's built-in memory test to check for RAM problems." 55 305 730 30 10 "Silver"))

    $script:Form.Controls.Add((New-Label "IMPORTANT: This test requires your computer to restart." 55 350 730 35 11 "Orange"))

    $script:Form.Controls.Add((New-Label "The test runs before Windows starts. Save your work and close your applications first." 55 390 730 50 10 "Silver"))

    $script:Form.Controls.Add((New-Button "Launch Windows Memory Diagnostic" 55 465 330 55 {
        Start-WindowsMemoryDiagnostic
    }))

    $script:Form.Controls.Add((New-Label "Your computer will not restart until you confirm the restart." 55 535 730 35 10 "LightGreen"))
}

function Show-Report {
    param($Title,$Lines)

    $script:Form.Controls.Clear()
    $script:Form.Controls.Add((New-Label $Title 30 20 750 40 22))

    $panel = New-Object System.Windows.Forms.Panel
    $panel.Location = New-Object System.Drawing.Point(30,75)
    $panel.Size = New-Object System.Drawing.Size(770,490)
    $panel.AutoScroll = $true
    $panel.BackColor = [System.Drawing.Color]::FromArgb(30,36,47)

    $y = 15
    foreach ($line in $Lines) {
        $color = "White"

        if ($line -match "PASS") {
            $color = "LightGreen"
        }
        elseif ($line -match "WARNING|Attention|FAIL") {
            $color = "Orange"
        }
        elseif ($line -match "Not Available|Unavailable") {
            $color = "Silver"
        }

        $label = New-Label $line 15 $y 720 42 10 $color
        $panel.Controls.Add($label)
        $y += 43
    }

    $script:Form.Controls.Add($panel)

    $script:Form.Controls.Add((New-Button "Back" 30 585 130 40 {
        Show-Home
    }))

    $script:Form.Controls.Add((New-Button "Refresh" 175 585 130 40 {
        Get-MemoryData
        Run-Quick
    }))
}

function Run-Quick {
    Get-MemoryData

    $lines = @()
    $total = Get-TotalMemoryGB

    $lines += "MEMORY CHECK RESULT"
    $lines += ""

    if ($null -ne $total) {
        $lines += "PASS: Windows reports $total GB of installed memory"
    }
    else {
        $lines += "WARNING: Could not retrieve installed memory information"
    }

    $lines += "Detected memory modules: $($script:MemoryModules.Count)"
    $lines += ""

    if ($script:MemoryModules.Count -gt 0) {
        $lines += "PASS: Memory module information is available"
    }
    else {
        $lines += "Not Available: Individual memory module information"
    }

    $lines += ""
    $lines += "This check reads information from Windows."
    $lines += "It does not perform a full memory stability test."
    $lines += "For a deeper test, use Windows Memory Diagnostic."

    $finalStatus = if ($null -ne $total) { "PASS" } else { "INCOMPLETE" }
    Write-PCDiagnosticsResult -Name "Memory" -Status $finalStatus -Details "Windows memory information check only; no RAM stability test was performed."
    Show-Report "Quick Memory Check" $lines
}

function Run-Guided {
    Get-MemoryData

    $lines = @()
    $total = Get-TotalMemoryGB

    $lines += "STEP 1 OF 3 - INSTALLED MEMORY"

    if ($null -ne $total) {
        $lines += "PASS: $total GB of RAM detected"
    }
    else {
        $lines += "WARNING: Memory capacity unavailable"
    }

    $lines += ""
    $lines += "STEP 2 OF 3 - MEMORY MODULES"

    if ($script:MemoryModules.Count -gt 0) {
        $lines += "PASS: Found $($script:MemoryModules.Count) memory module(s)"
    }
    else {
        $lines += "Not Available: Module information"
    }

    $lines += ""
    $lines += "STEP 3 OF 3 - WINDOWS MEMORY STATUS"

    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop

        if ($os.TotalVisibleMemorySize -gt 0) {
            $lines += "PASS: Windows is reporting usable physical memory"
        }
        else {
            $lines += "WARNING: Windows memory information unavailable"
        }
    }
    catch {
        $lines += "Not Available: Windows memory status"
    }

    $lines += ""
    $lines += "For a deeper RAM test, consider Windows Memory Diagnostic."
    $lines += "That test requires a restart."

    $finalStatus = if ($null -ne $total) { "PASS" } else { "INCOMPLETE" }
    Write-PCDiagnosticsResult -Name "Memory" -Status $finalStatus -Details "Guided information check only; no RAM stability test was performed."
    Show-Report "Guided Memory Check" $lines
}

function Run-Advanced {
    Get-MemoryData

    $lines = @()
    $lines += "ADVANCED MEMORY REPORT"
    $lines += "Generated: $(Get-Date)"
    $lines += "Computer: $env:COMPUTERNAME"
    $lines += ""

    $total = Get-TotalMemoryGB
    $lines += "TOTAL MEMORY: $total GB"
    $lines += ""

    $lines += "MEMORY MODULES"

    if ($script:MemoryModules.Count -eq 0) {
        $lines += "No individual memory module information available."
    }

    foreach ($module in $script:MemoryModules) {
        $capacity = [math]::Round($module.Capacity / 1GB,2)

        $lines += "----------------------------------------"
        $lines += "Capacity: $capacity GB"
        $lines += "Manufacturer: $($module.Manufacturer)"
        $lines += "Part number: $($module.PartNumber)"
        $lines += "Serial number: $($module.SerialNumber)"
        $lines += "Speed: $($module.Speed) MHz"
        $lines += "Configured speed: $($module.ConfiguredClockSpeed) MHz"
        $lines += "Memory type code: $($module.MemoryType)"
        $lines += "Form factor code: $($module.FormFactor)"
        $lines += "Device locator: $($module.DeviceLocator)"
        $lines += "Bank locator: $($module.BankLabel)"
        $lines += "Data width: $($module.DataWidth) bits"
        $lines += "Total width: $($module.TotalWidth) bits"
    }

    $lines += ""
    $lines += "WINDOWS MEMORY INFORMATION"

    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop

        $lines += "Windows: $($os.Caption)"
        $lines += "Visible physical memory: $([math]::Round($os.TotalVisibleMemorySize/1MB,2)) GB"
        $lines += "Free physical memory: $([math]::Round($os.FreePhysicalMemory/1MB,2)) GB"
        $lines += "Virtual memory: $([math]::Round($os.TotalVirtualMemorySize/1MB,2)) GB"
        $lines += "Free virtual memory: $([math]::Round($os.FreeVirtualMemory/1MB,2)) GB"
    }
    catch {
        $lines += "Windows memory information unavailable."
    }

    $lines += ""
    $lines += "IMPORTANT NOTES"
    $lines += "This report reads information exposed by Windows."
    $lines += "It does not test RAM for intermittent faults."
    $lines += "Windows Memory Diagnostic can perform an additional test."
    $lines += "That test requires a restart."

    Show-Report "Advanced Memory Diagnostics" $lines
}

function Start-WindowsMemoryDiagnostic {
    $answer = [System.Windows.Forms.MessageBox]::Show(
        "Windows Memory Diagnostic checks your computer's RAM before Windows starts.`r`n`r`nIMPORTANT:`r`n- Save all open work first.`r`n- Your computer must restart.`r`n- The test runs before Windows loads.`r`n- You can review the results after signing back in.`r`n`r`nWould you like to schedule the test and restart now?",
        "Windows Memory Diagnostic - Restart Required",
        [System.Windows.Forms.MessageBoxButtons]::YesNo,
        [System.Windows.Forms.MessageBoxIcon]::Warning
    )

    if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) {
        return
    }

    try {
        $exe = Join-Path $env:SystemRoot "System32\mdsched.exe"

        if (-not (Test-Path $exe)) {
            throw "Windows Memory Diagnostic could not be found."
        }

        Start-Process -FilePath $exe -ErrorAction Stop
    }
    catch {
        [System.Windows.Forms.MessageBox]::Show(
            "Windows Memory Diagnostic could not be launched.`r`n`r`n$($_.Exception.Message)",
            "Unable to Launch",
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Error
        )
    }
}

Get-MemoryData
Show-Home
[void]$script:Form.ShowDialog()
