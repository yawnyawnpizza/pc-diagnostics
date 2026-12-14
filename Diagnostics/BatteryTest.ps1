
# ============================================================
# PC Diagnostics - Battery Test
# Version 1.0
# Windows 10 / 11
# ============================================================

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Main application integration bridge (safe when run standalone).
. (Join-Path $PSScriptRoot 'Integration.ps1')
$script:PCDiagnosticsName = 'Battery'

[System.Windows.Forms.Application]::EnableVisualStyles()

# ------------------------------------------------------------
# Theme
# ------------------------------------------------------------

$script:Dark = [System.Drawing.Color]::FromArgb(24, 30, 42)
$script:Panel = [System.Drawing.Color]::FromArgb(37, 46, 62)
$script:PanelLight = [System.Drawing.Color]::FromArgb(47, 58, 76)
$script:White = [System.Drawing.Color]::White
$script:Muted = [System.Drawing.Color]::FromArgb(175, 185, 200)
$script:Blue = [System.Drawing.Color]::FromArgb(55, 125, 210)
$script:Green = [System.Drawing.Color]::FromArgb(65, 175, 115)
$script:Red = [System.Drawing.Color]::FromArgb(205, 80, 80)
$script:Yellow = [System.Drawing.Color]::FromArgb(210, 165, 65)

$script:BatteryData = $null
$script:GuidedIndex = 0
$script:GuidedResults = @()
$script:AdvancedReport = ""

# ------------------------------------------------------------
# Main window
# ------------------------------------------------------------

$form = New-Object System.Windows.Forms.Form
$form.Text = "PC Diagnostics - Battery"
$form.Size = New-Object System.Drawing.Size(780, 650)
$form.MinimumSize = New-Object System.Drawing.Size(700, 550)
$form.StartPosition = "CenterScreen"
$form.BackColor = $script:Dark
$form.ForeColor = $script:White
$form.Font = New-Object System.Drawing.Font("Segoe UI", 10)

# ------------------------------------------------------------
# UI helpers
# ------------------------------------------------------------

function New-Label {
    param(
        [string]$Text,
        [int]$X,
        [int]$Y,
        [int]$Width,
        [int]$Height,
        [int]$Size = 10,
        [System.Drawing.Color]$Color = $script:White,
        [bool]$Bold = $false
    )

    $label = New-Object System.Windows.Forms.Label
    $label.Text = $Text
    $label.Location = New-Object System.Drawing.Point($X, $Y)
    $label.Size = New-Object System.Drawing.Size($Width, $Height)
    $label.ForeColor = $Color

    $style = [System.Drawing.FontStyle]::Regular
    if ($Bold) {
        $style = [System.Drawing.FontStyle]::Bold
    }

    $label.Font = New-Object System.Drawing.Font("Segoe UI", $Size, $style)
    return $label
}

function New-Button {
    param(
        [string]$Text,
        [int]$X,
        [int]$Y,
        [int]$Width,
        [int]$Height,
        [System.Drawing.Color]$Color = $script:Blue
    )

    $button = New-Object System.Windows.Forms.Button
    $button.Text = $Text
    $button.Location = New-Object System.Drawing.Point($X, $Y)
    $button.Size = New-Object System.Drawing.Size($Width, $Height)
    $button.BackColor = $Color
    $button.ForeColor = $script:White
    $button.FlatStyle = "Flat"
    $button.FlatAppearance.BorderSize = 0
    $button.Font = New-Object System.Drawing.Font(
        "Segoe UI", 10, [System.Drawing.FontStyle]::Bold
    )

    return $button
}

function Clear-Screen {
    $form.Controls.Clear()
}

function Get-StatusColor {
    param([string]$Status)

    switch ($Status) {
        "PASS" { return $script:Green }
        "FAIL" { return $script:Red }
        "NA"   { return $script:Muted }
        default { return $script:Yellow }
    }
}

function Get-StatusText {
    param([string]$Status)

    switch ($Status) {
        "PASS" { return "WORKING" }
        "FAIL" { return "NEEDS ATTENTION" }
        "NA"   { return "NOT APPLICABLE" }
        default { return "NOT AVAILABLE" }
    }
}

# ------------------------------------------------------------
# Battery information
# ------------------------------------------------------------

function Get-BatteryInformation {
    $batteries = @()
    $queryError = $false

    try {
        $batteries = @(
            Get-CimInstance -ClassName Win32_Battery -ErrorAction Stop
        )
    }
    catch {
        $queryError = $true
    }

    if ($batteries.Count -eq 0) {
        if ($queryError) {
            return [PSCustomObject]@{
                Detected = $null
                QueryError = $true
                Batteries = @()
                Charge = $null
                Status = "Unknown"
                Health = $null
                DesignCapacity = $null
                FullCapacity = $null
                Details = "Windows could not retrieve battery information."
            }
        }

        return [PSCustomObject]@{
            Detected = $false
            QueryError = $false
            Batteries = @()
            Charge = $null
            Status = "No internal battery detected"
            Health = $null
            DesignCapacity = $null
            FullCapacity = $null
            Details = "No internal battery was reported by Windows."
        }
    }

    # Use the first reported battery for charge and status.
    $battery = $batteries[0]

    $charge = $null
    if ($null -ne $battery.EstimatedChargeRemaining) {
        $charge = [int]$battery.EstimatedChargeRemaining
    }

    $batteryStatus = "Unknown"

    switch ([int]$battery.BatteryStatus) {
        1  { $batteryStatus = "Other" }
        2  { $batteryStatus = "Unknown" }
        3  { $batteryStatus = "Fully charged" }
        4  { $batteryStatus = "Low" }
        5  { $batteryStatus = "Critical" }
        6  { $batteryStatus = "Charging" }
        7  { $batteryStatus = "Charging" }
        8  { $batteryStatus = "Charging - low" }
        9  { $batteryStatus = "Charging - critical" }
        10 { $batteryStatus = "Undefined" }
        11 { $batteryStatus = "Partially charged" }
    }

    # Try to retrieve battery capacity information.
    $designCapacity = $null
    $fullCapacity = $null
    $health = $null

    try {
        $staticData = @(
            Get-CimInstance -Namespace root\wmi `
                -ClassName BatteryStaticData -ErrorAction Stop
        )

        $fullData = @(
            Get-CimInstance -Namespace root\wmi `
                -ClassName BatteryFullChargedCapacity -ErrorAction Stop
        )

        if ($staticData.Count -gt 0 -and $fullData.Count -gt 0) {
            $designCapacity = [double]$staticData[0].DesignedCapacity
            $fullCapacity = [double]$fullData[0].FullChargedCapacity

            if ($designCapacity -gt 0 -and $fullCapacity -gt 0) {
                $health = [math]::Round(
                    ($fullCapacity / $designCapacity) * 100
                )
            }
        }
    }
    catch {
        # Some battery drivers do not expose capacity information.
        # This is not automatically a battery failure.
    }

    return [PSCustomObject]@{
        Detected = $true
        QueryError = $false
        Batteries = $batteries
        Charge = $charge
        Status = $batteryStatus
        Health = $health
        DesignCapacity = $designCapacity
        FullCapacity = $fullCapacity
        Details = "Windows detected $($batteries.Count) internal battery device(s)."
    }
}

function Update-BatteryInformation {
    $script:BatteryData = Get-BatteryInformation
}

# ------------------------------------------------------------
# Individual checks
# ------------------------------------------------------------

function Get-BatteryDetectionCheck {
    if ($null -eq $script:BatteryData.Detected) {
        return [PSCustomObject]@{
            Title = "Battery detection"
            Description = "Windows could not retrieve battery information."
            Status = "INFO"
            Detail = "Detection unavailable."
        }
    }

    if (-not $script:BatteryData.Detected) {
        return [PSCustomObject]@{
            Title = "Battery detection"
            Description = "No internal battery detected. This is normal for desktop computers."
            Status = "NA"
            Detail = "No internal battery."
        }
    }

    return [PSCustomObject]@{
        Title = "Battery detection"
        Description = "Windows successfully detected an internal battery."
        Status = "PASS"
        Detail = "$($script:BatteryData.Batteries.Count) battery device(s) detected."
    }
}

function Get-BatteryChargeCheck {
    if ($script:BatteryData.Detected -eq $false) {
        return [PSCustomObject]@{
            Title = "Battery charge"
            Description = "Not applicable because no internal battery was detected."
            Status = "NA"
            Detail = "No battery."
        }
    }

    if ($script:BatteryData.Detected -ne $true -or
        $null -eq $script:BatteryData.Charge) {
        return [PSCustomObject]@{
            Title = "Battery charge"
            Description = "Windows could not retrieve the battery charge level."
            Status = "INFO"
            Detail = "Charge unavailable."
        }
    }

    $charge = [int]$script:BatteryData.Charge

    if ($charge -le 10) {
        $status = "INFO"
        $description = "Battery charge is low. Consider connecting the charger."
    }
    else {
        $status = "PASS"
        $description = "Windows successfully retrieved the battery charge level."
    }

    return [PSCustomObject]@{
        Title = "Battery charge"
        Description = "$description Current charge: $charge%."
        Status = $status
        Detail = "$charge%"
    }
}

function Get-BatteryHealthCheck {
    if ($script:BatteryData.Detected -eq $false) {
        return [PSCustomObject]@{
            Title = "Battery health"
            Description = "Not applicable because no internal battery was detected."
            Status = "NA"
            Detail = "No battery."
        }
    }

    if ($script:BatteryData.Detected -ne $true -or
        $null -eq $script:BatteryData.Health) {
        return [PSCustomObject]@{
            Title = "Battery health"
            Description = "Battery health information is not available from this device."
            Status = "INFO"
            Detail = "Health unavailable."
        }
    }

    $health = [int]$script:BatteryData.Health

    if ($health -lt 50) {
        $status = "FAIL"
        $description = "Reported battery capacity is significantly below its original design capacity."
    }
    elseif ($health -lt 80) {
        $status = "INFO"
        $description = "Reported battery capacity has decreased from its original design capacity."
    }
    else {
        $status = "PASS"
        $description = "Reported battery capacity is in a good range."
    }

    return [PSCustomObject]@{
        Title = "Battery health"
        Description = "$description Estimated capacity: $health%."
        Status = $status
        Detail = "$health% of design capacity."
    }
}

function Get-BatteryPowerCheck {
    if ($script:BatteryData.Detected -eq $false) {
        return [PSCustomObject]@{
            Title = "Charging status"
            Description = "Not applicable because no internal battery was detected."
            Status = "NA"
            Detail = "No battery."
        }
    }

    if ($script:BatteryData.Detected -ne $true) {
        return [PSCustomObject]@{
            Title = "Charging status"
            Description = "Windows could not retrieve the charging status."
            Status = "INFO"
            Detail = "Status unavailable."
        }
    }

    $status = $script:BatteryData.Status

    return [PSCustomObject]@{
        Title = "Charging status"
        Description = "Windows reports: $status."
        Status = "PASS"
        Detail = $status
    }
}

function Get-AllBatteryResults {
    return @(
        Get-BatteryDetectionCheck
        Get-BatteryChargeCheck
        Get-BatteryHealthCheck
        Get-BatteryPowerCheck
    )
}

# ------------------------------------------------------------
# Welcome screen
# ------------------------------------------------------------

function Show-Home {
    Clear-Screen

    $form.Controls.Add((New-Label "Battery Diagnostics" 30 25 700 45 23 $script:White $true))
    $form.Controls.Add((New-Label "Check your computer's battery and power information." 33 75 700 30 11 $script:Muted))

    $quick = New-Button "Quick Check" 45 145 300 75 $script:Blue
    $quick.Font = New-Object System.Drawing.Font("Segoe UI", 15, [System.Drawing.FontStyle]::Bold)
    $quick.Add_Click({ Show-QuickCheck })
    $form.Controls.Add($quick)

    $guided = New-Button "Guided Check" 385 145 300 75 $script:PanelLight
    $guided.Font = New-Object System.Drawing.Font("Segoe UI", 15, [System.Drawing.FontStyle]::Bold)
    $guided.Add_Click({ Start-GuidedCheck })
    $form.Controls.Add($guided)

    $advanced = New-Button "Advanced Diagnostics" 45 285 640 75 ([System.Drawing.Color]::FromArgb(65, 75, 95))
    $advanced.Font = New-Object System.Drawing.Font("Segoe UI", 15, [System.Drawing.FontStyle]::Bold)
    $advanced.Add_Click({ Show-Advanced })
    $form.Controls.Add($advanced)

    $form.Controls.Add((New-Label "Automatically checks battery information." 45 230 300 35 9 $script:Muted))
    $form.Controls.Add((New-Label "Explains each check one step at a time." 385 230 300 35 9 $script:Muted))
    $form.Controls.Add((New-Label "Detailed battery capacity and power information." 45 370 640 35 10 $script:Muted))

    $close = New-Button "Close" 570 525 115 38 $script:PanelLight
    $close.Add_Click({ $form.Close() })
    $form.Controls.Add($close)
}

# ------------------------------------------------------------
# Quick Check
# ------------------------------------------------------------

function Show-QuickCheck {
    Clear-Screen

    $form.Controls.Add((New-Label "Battery Quick Check" 25 20 700 40 21 $script:White $true))
    $form.Controls.Add((New-Label "Checking battery information..." 28 65 700 25 10 $script:Muted))

    $form.Refresh()
    Update-BatteryInformation
    $results = @(Get-AllBatteryResults)
    if ($script:BatteryData.Detected -eq $false) {
        Write-PCDiagnosticsResult -Name "Battery" -Status "NOT APPLICABLE" -Details "No internal battery detected; normal for desktop computers."
    }
    else {
        $failures = @($results | Where-Object Status -eq "FAIL").Count
        $passes = @($results | Where-Object Status -eq "PASS").Count
        $finalStatus = if ($failures -gt 0) { "FAIL" } elseif ($passes -gt 0) { "PASS" } else { "INCOMPLETE" }
        Write-PCDiagnosticsResult -Name "Battery" -Status $finalStatus -Details "Quick check: $passes passing check(s), $failures failed check(s)."
    }

    if ($script:BatteryData.Detected -eq $false) {
        $form.Controls.Add((New-Label "No internal battery detected." 28 110 680 35 17 $script:Muted $true))
        $form.Controls.Add((New-Label "This is normal for desktop computers. Battery-specific tests are not applicable." 28 155 680 55 11 $script:Muted))
        $form.Controls.Add((New-Label "Your computer can still use an external UPS, but this test cannot read it unless Windows exposes its information." 28 220 680 65 9 $script:Muted))
    }
    else {
        $top = 110

        foreach ($item in $results) {
            $panel = New-Object System.Windows.Forms.Panel
            $panel.Location = New-Object System.Drawing.Point(25, $top)
            $panel.Size = New-Object System.Drawing.Size(700, 82)
            $panel.BackColor = $script:Panel

            $panel.Controls.Add((New-Label $item.Title 18 10 450 25 12 $script:White $true))
            $panel.Controls.Add((New-Label $item.Description 18 40 480 35 9 $script:Muted))
            $panel.Controls.Add((New-Label (Get-StatusText $item.Status) 510 25 175 35 9 (Get-StatusColor $item.Status) $true))

            $form.Controls.Add($panel)
            $top += 90
        }
    }

    $again = New-Button "Run Again" 25 510 140 40 $script:Blue
    $again.Add_Click({ Show-QuickCheck })
    $form.Controls.Add($again)

    $home = New-Button "Back" 180 510 120 40 $script:PanelLight
    $home.Add_Click({ Show-Home })
    $form.Controls.Add($home)

    $close = New-Button "Close" 585 510 140 40 $script:PanelLight
    $close.Add_Click({ $form.Close() })
    $form.Controls.Add($close)
}

# ------------------------------------------------------------
# Guided Check
# ------------------------------------------------------------

function Start-GuidedCheck {
    Update-BatteryInformation
    $script:GuidedIndex = 0
    $script:GuidedResults = @()
    Show-GuidedStep
}

function Show-GuidedStep {
    Clear-Screen

    $tests = @(
        @{
            Name = "Battery detection"
            Result = (Get-BatteryDetectionCheck)
        },
        @{
            Name = "Battery charge"
            Result = (Get-BatteryChargeCheck)
        },
        @{
            Name = "Battery health"
            Result = (Get-BatteryHealthCheck)
        },
        @{
            Name = "Charging status"
            Result = (Get-BatteryPowerCheck)
        }
    )

    if ($script:GuidedIndex -ge $tests.Count) {
        Show-GuidedSummary
        return
    }

    $current = $tests[$script:GuidedIndex]
    $result = $current.Result

    $form.Controls.Add((New-Label "Guided Battery Check" 25 20 700 40 21 $script:White $true))
    $form.Controls.Add((New-Label "Step $($script:GuidedIndex + 1) of $($tests.Count)" 28 65 700 25 10 $script:Muted))

    $progress = New-Object System.Windows.Forms.ProgressBar
    $progress.Location = New-Object System.Drawing.Point(28, 100)
    $progress.Size = New-Object System.Drawing.Size(690, 12)
    $progress.Minimum = 0
    $progress.Maximum = $tests.Count
    $progress.Value = $script:GuidedIndex
    $form.Controls.Add($progress)

    $panel = New-Object System.Windows.Forms.Panel
    $panel.Location = New-Object System.Drawing.Point(28, 145)
    $panel.Size = New-Object System.Drawing.Size(690, 230)
    $panel.BackColor = $script:Panel

    $panel.Controls.Add((New-Label $current.Name 25 25 630 35 17 $script:White $true))
    $panel.Controls.Add((New-Label $result.Description 25 80 630 75 11 $script:Muted))
    $panel.Controls.Add((New-Label (Get-StatusText $result.Status) 25 165 630 35 15 (Get-StatusColor $result.Status) $true))

    $form.Controls.Add($panel)
    $script:GuidedResults += $result

    $next = New-Button "Next Step" 28 420 150 42 $script:Blue

    if ($script:GuidedIndex -eq ($tests.Count - 1)) {
        $next.Text = "View Results"
    }

    $next.Add_Click({
        $script:GuidedIndex++
        Show-GuidedStep
    })
    $form.Controls.Add($next)

    $back = New-Button "Back" 190 420 120 42 $script:PanelLight
    $back.Add_Click({ Show-Home })
    $form.Controls.Add($back)

    $close = New-Button "Close" 590 420 130 42 $script:PanelLight
    $close.Add_Click({ $form.Close() })
    $form.Controls.Add($close)
}

function Show-GuidedSummary {
    Clear-Screen
    if ($script:BatteryData.Detected -eq $false) {
        $finalStatus = "NOT APPLICABLE"
    }
    else {
        $failures = @($script:GuidedResults | Where-Object Status -eq "FAIL").Count
        $passes = @($script:GuidedResults | Where-Object Status -eq "PASS").Count
        $finalStatus = if ($failures -gt 0) { "FAIL" } elseif ($passes -gt 0) { "PASS" } else { "INCOMPLETE" }
    }
    Write-PCDiagnosticsResult -Name "Battery" -Status $finalStatus -Details "Guided battery checks completed."

    $form.Controls.Add((New-Label "Battery Check Complete" 25 25 700 40 21 $script:White $true))
    $form.Controls.Add((New-Label "Here's a summary of your results." 28 70 700 25 10 $script:Muted))

    $top = 110

    foreach ($item in $script:GuidedResults) {
        $panel = New-Object System.Windows.Forms.Panel
        $panel.Location = New-Object System.Drawing.Point(25, $top)
        $panel.Size = New-Object System.Drawing.Size(700, 78)
        $panel.BackColor = $script:Panel

        $panel.Controls.Add((New-Label $item.Title 18 8 450 25 12 $script:White $true))
        $panel.Controls.Add((New-Label $item.Description 18 38 480 32 9 $script:Muted))
        $panel.Controls.Add((New-Label (Get-StatusText $item.Status) 510 25 175 30 9 (Get-StatusColor $item.Status) $true))

        $form.Controls.Add($panel)
        $top += 85
    }

    $again = New-Button "Start Again" 25 465 145 40 $script:Blue
    $again.Add_Click({ Start-GuidedCheck })
    $form.Controls.Add($again)

    $home = New-Button "Home" 185 465 120 40 $script:PanelLight
    $home.Add_Click({ Show-Home })
    $form.Controls.Add($home)

    $close = New-Button "Close" 585 465 140 40 $script:PanelLight
    $close.Add_Click({ $form.Close() })
    $form.Controls.Add($close)
}

# ------------------------------------------------------------
# Advanced Diagnostics
# ------------------------------------------------------------

function Show-Advanced {
    Clear-Screen

    $form.Controls.Add((New-Label "Advanced Battery Diagnostics" 25 20 700 40 21 $script:White $true))
    $form.Controls.Add((New-Label "Detailed battery and Windows power information." 28 65 700 25 10 $script:Muted))

    $output = New-Object System.Windows.Forms.TextBox
    $output.Location = New-Object System.Drawing.Point(25, 105)
    $output.Size = New-Object System.Drawing.Size(700, 390)
    $output.Multiline = $true
    $output.ReadOnly = $true
    $output.ScrollBars = "Vertical"
    $output.WordWrap = $false
    $output.BackColor = [System.Drawing.Color]::FromArgb(18, 23, 33)
    $output.ForeColor = [System.Drawing.Color]::FromArgb(220, 230, 240)
    $output.Font = New-Object System.Drawing.Font("Consolas", 9)
    $output.Anchor = "Top, Bottom, Left, Right"
    $form.Controls.Add($output)

    $output.Text = "Collecting battery information..."
    $form.Refresh()

    Update-BatteryInformation

    $lines = @()
    $lines += "PC DIAGNOSTICS - ADVANCED BATTERY REPORT"
    $lines += "Generated: $(Get-Date)"
    $lines += "============================================================"
    $lines += ""

    if ($script:BatteryData.Detected -eq $false) {
        $lines += "BATTERY DETECTION"
        $lines += "------------------------------------------------------------"
        $lines += "No internal battery was detected by Windows."
        $lines += "This is normal for desktop computers."
        $lines += ""
        $lines += "An external UPS may provide backup power."
        $lines += "This test cannot read an unconnected UPS."
    }
    elseif ($null -eq $script:BatteryData.Detected) {
        $lines += "BATTERY DETECTION"
        $lines += "------------------------------------------------------------"
        $lines += "Windows could not retrieve battery information."
        $lines += "This does not necessarily mean the battery is faulty."
    }
    else {
        $lines += "BATTERY SUMMARY"
        $lines += "------------------------------------------------------------"
        $lines += "Battery count: $($script:BatteryData.Batteries.Count)"
        $lines += "Charge: $($script:BatteryData.Charge)%"
        $lines += "Power status: $($script:BatteryData.Status)"
        $lines += "Estimated health: $($script:BatteryData.Health)%"
        $lines += "Design capacity: $($script:BatteryData.DesignCapacity)"
        $lines += "Full charge capacity: $($script:BatteryData.FullCapacity)"
        $lines += ""

        $lines += "BATTERY DETAILS"
        $lines += "------------------------------------------------------------"

        foreach ($battery in $script:BatteryData.Batteries) {
            $lines += ""
            $lines += "Name: $($battery.Name)"
            $lines += "Device ID: $($battery.DeviceID)"
            $lines += "PNP Device ID: $($battery.PNPDeviceID)"
            $lines += "Status: $($battery.Status)"
            $lines += "Battery status code: $($battery.BatteryStatus)"
            $lines += "Estimated charge: $($battery.EstimatedChargeRemaining)%"
            $lines += "Estimated runtime: $($battery.EstimatedRunTime)"
            $lines += "Design voltage: $($battery.DesignVoltage)"
            $lines += "Chemistry: $($battery.Chemistry)"
        }

        $lines += ""
        $lines += "CAPACITY INFORMATION"
        $lines += "------------------------------------------------------------"
        $lines += "Design capacity: $($script:BatteryData.DesignCapacity)"
        $lines += "Full charge capacity: $($script:BatteryData.FullCapacity)"
        $lines += "Estimated capacity health: $($script:BatteryData.Health)%"
    }

    $lines += ""
    $lines += "WINDOWS POWER INFORMATION"
    $lines += "------------------------------------------------------------"

    try {
        $powerScheme = powercfg.exe /getactivescheme 2>&1
        $lines += "Active power scheme:"
        $lines += ($powerScheme | Out-String).Trim()
    }
    catch {
        $lines += "Active power scheme: Not available"
    }

    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $lines += ""
        $lines += "Windows: $($os.Caption)"
        $lines += "Version: $($os.Version)"
        $lines += "Build: $($os.BuildNumber)"
    }
    catch {
        $lines += "Windows information unavailable."
    }

    $lines += ""
    $lines += "============================================================"
    $lines += "END OF REPORT"

    $script:AdvancedReport = $lines -join [Environment]::NewLine
    $output.Text = $script:AdvancedReport

    $copy = New-Button "Copy Results" 25 515 150 40 $script:Blue
    $copy.Add_Click({
        try {
            [System.Windows.Forms.Clipboard]::SetText($script:AdvancedReport)
            [System.Windows.Forms.MessageBox]::Show(
                "The diagnostic report has been copied.",
                "PC Diagnostics",
                [System.Windows.Forms.MessageBoxButtons]::OK,
                [System.Windows.Forms.MessageBoxIcon]::Information
            )
        }
        catch {
            [System.Windows.Forms.MessageBox]::Show("Could not copy the report.")
        }
    })
    $form.Controls.Add($copy)

    $refresh = New-Button "Refresh" 190 515 120 40 $script:PanelLight
    $refresh.Add_Click({ Show-Advanced })
    $form.Controls.Add($refresh)

    $home = New-Button "Back" 455 515 120 40 $script:PanelLight
    $home.Add_Click({ Show-Home })
    $form.Controls.Add($home)

    $close = New-Button "Close" 585 515 140 40 $script:PanelLight
    $close.Add_Click({ $form.Close() })
    $form.Controls.Add($close)
}

# ------------------------------------------------------------
# Start
# ------------------------------------------------------------

Show-Home
[void]$form.ShowDialog()
