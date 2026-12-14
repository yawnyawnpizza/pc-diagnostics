
# ============================================================
# PC Diagnostics - Bluetooth Test
# Version 3.0
# Windows 10 / 11
# ============================================================

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Main application integration bridge (safe when run standalone).
. (Join-Path $PSScriptRoot 'Integration.ps1')
$script:PCDiagnosticsName = 'Bluetooth'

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

$script:Results = @()
$script:GuidedIndex = 0

# ------------------------------------------------------------
# Main window
# ------------------------------------------------------------

$form = New-Object System.Windows.Forms.Form
$form.Text = "PC Diagnostics - Bluetooth"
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
    if ($Bold) { $style = [System.Drawing.FontStyle]::Bold }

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
    $button.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)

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
        default { return $script:Yellow }
    }
}

function Get-StatusText {
    param([string]$Status)

    switch ($Status) {
        "PASS" { return "WORKING" }
        "FAIL" { return "NEEDS ATTENTION" }
        default { return "NOT CONFIRMED" }
    }
}

# ------------------------------------------------------------
# Diagnostic engine
# ------------------------------------------------------------

function Get-BluetoothHardware {
    try {
        $devices = @(Get-PnpDevice -Class Bluetooth -ErrorAction Stop)

        $adapters = @($devices | Where-Object {
            $_.FriendlyName -notmatch "Microsoft Bluetooth Enumerator" -and
            $_.FriendlyName -notmatch "Microsoft Bluetooth LE Enumerator" -and
            $_.FriendlyName -notmatch "RFCOMM" -and
            $_.FriendlyName -notmatch "Protocol TDI"
        })

        if ($adapters.Count -gt 0) {
            return [PSCustomObject]@{
                Title = "Bluetooth hardware"
                Description = "Bluetooth hardware has been detected."
                Status = "PASS"
                Detail = $adapters[0].FriendlyName
            }
        }

        if ($devices.Count -gt 0) {
            return [PSCustomObject]@{
                Title = "Bluetooth hardware"
                Description = "Windows found Bluetooth components, but could not identify the adapter."
                Status = "INFO"
                Detail = "Hardware could not be confirmed."
            }
        }

        return [PSCustomObject]@{
            Title = "Bluetooth hardware"
            Description = "No Bluetooth adapter was detected."
            Status = "FAIL"
            Detail = "No adapter found."
        }
    }
    catch {
        return [PSCustomObject]@{
            Title = "Bluetooth hardware"
            Description = "Windows could not check for Bluetooth hardware."
            Status = "INFO"
            Detail = "Hardware check unavailable."
        }
    }
}

function Get-BluetoothDriver {
    try {
        $devices = @(Get-PnpDevice -Class Bluetooth -ErrorAction Stop)

        $adapters = @($devices | Where-Object {
            $_.FriendlyName -notmatch "Microsoft Bluetooth Enumerator" -and
            $_.FriendlyName -notmatch "Microsoft Bluetooth LE Enumerator" -and
            $_.FriendlyName -notmatch "RFCOMM" -and
            $_.FriendlyName -notmatch "Protocol TDI"
        })

        if ($adapters.Count -eq 0) {
            return [PSCustomObject]@{
                Title = "Bluetooth device status"
                Description = "There is no identified adapter to check."
                Status = "INFO"
                Detail = "No adapter available."
            }
        }

        $problem = @($adapters | Where-Object { $_.Status -ne "OK" })

        if ($problem.Count -eq 0) {
            return [PSCustomObject]@{
                Title = "Bluetooth device status"
                Description = "Windows reports that your Bluetooth hardware is working."
                Status = "PASS"
                Detail = "No device problems reported."
            }
        }

        return [PSCustomObject]@{
            Title = "Bluetooth device status"
            Description = "Windows has reported a problem with your Bluetooth hardware."
            Status = "FAIL"
            Detail = "Device may need attention."
        }
    }
    catch {
        return [PSCustomObject]@{
            Title = "Bluetooth device status"
            Description = "Windows could not check the device status."
            Status = "INFO"
            Detail = "Status check unavailable."
        }
    }
}

function Get-BluetoothService {
    try {
        $service = Get-Service -Name "bthserv" -ErrorAction Stop

        if ($service.Status -eq "Running") {
            return [PSCustomObject]@{
                Title = "Bluetooth Windows service"
                Description = "The Windows Bluetooth service is running."
                Status = "PASS"
                Detail = "Ready."
            }
        }

        return [PSCustomObject]@{
            Title = "Bluetooth Windows service"
            Description = "The service is currently inactive. Windows normally starts it when needed."
            Status = "INFO"
            Detail = "Stopped."
        }
    }
    catch {
        return [PSCustomObject]@{
            Title = "Bluetooth Windows service"
            Description = "Windows could not check its Bluetooth service."
            Status = "INFO"
            Detail = "Service check unavailable."
        }
    }
}

function Get-AllBluetoothResults {
    return @(
        Get-BluetoothHardware
        Get-BluetoothDriver
        Get-BluetoothService
    )
}

# ------------------------------------------------------------
# Welcome screen
# ------------------------------------------------------------

function Show-Home {
    Clear-Screen

    $form.Controls.Add((New-Label "Bluetooth Diagnostics" 30 25 700 45 23 $script:White $true))
    $form.Controls.Add((New-Label "Choose how you'd like to test your Bluetooth system." 33 75 700 30 11 $script:Muted))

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

    $form.Controls.Add((New-Label "Automatically checks your Bluetooth system." 45 230 300 35 9 $script:Muted))
    $form.Controls.Add((New-Label "Explains each check one step at a time." 385 230 300 35 9 $script:Muted))
    $form.Controls.Add((New-Label "Detailed hardware, driver, and service information." 45 370 640 35 10 $script:Muted))

    $close = New-Button "Close" 570 525 115 38 $script:PanelLight
    $close.Add_Click({ $form.Close() })
    $form.Controls.Add($close)
}

# ------------------------------------------------------------
# Quick Check
# ------------------------------------------------------------

function Show-QuickCheck {
    Clear-Screen

    $form.Controls.Add((New-Label "Bluetooth Quick Check" 25 20 700 40 21 $script:White $true))
    $form.Controls.Add((New-Label "Checking your Bluetooth system..." 28 65 700 25 10 $script:Muted))

    $form.Refresh()
    $script:Results = @(Get-AllBluetoothResults)

    $failures = @($script:Results | Where-Object Status -eq "FAIL").Count
    $passes = @($script:Results | Where-Object Status -eq "PASS").Count
    $finalStatus = if ($failures -gt 0) { "FAIL" } elseif ($passes -gt 0) { "PASS" } else { "INCOMPLETE" }
    Write-PCDiagnosticsResult -Name "Bluetooth" -Status $finalStatus -Details "Quick check: $passes passing check(s), $failures failed check(s)."

    $top = 115

    foreach ($item in $script:Results) {
        $panel = New-Object System.Windows.Forms.Panel
        $panel.Location = New-Object System.Drawing.Point(25, $top)
        $panel.Size = New-Object System.Drawing.Size(700, 100)
        $panel.BackColor = $script:Panel

        $panel.Controls.Add((New-Label $item.Title 18 12 450 25 12 $script:White $true))
        $panel.Controls.Add((New-Label $item.Description 18 43 450 40 9 $script:Muted))
        $panel.Controls.Add((New-Label (Get-StatusText $item.Status) 490 28 190 35 10 (Get-StatusColor $item.Status) $true))

        $form.Controls.Add($panel)
        $top += 112
    }

    if ($failures -gt 0) {
        $overall = "Some Bluetooth checks need attention."
        $overallColor = $script:Red
    }
    elseif ($passes -gt 0) {
        $overall = "Your Bluetooth checks are complete."
        $overallColor = $script:Green
    }
    else {
        $overall = "Bluetooth could not be fully confirmed."
        $overallColor = $script:Yellow
    }

    $form.Controls.Add((New-Label $overall 28 455 680 30 12 $overallColor $true))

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
    $script:Results = @()
    $script:GuidedIndex = 0
    Show-GuidedStep
}

function Show-GuidedStep {
    Clear-Screen

    $tests = @(
        @{ Name = "Bluetooth hardware"; Function = "Hardware" },
        @{ Name = "Bluetooth device status"; Function = "Driver" },
        @{ Name = "Bluetooth service"; Function = "Service" }
    )

    if ($script:GuidedIndex -ge $tests.Count) {
        Show-GuidedSummary
        return
    }

    $current = $tests[$script:GuidedIndex]

    $form.Controls.Add((New-Label "Guided Bluetooth Check" 25 20 700 40 21 $script:White $true))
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

    switch ($current.Function) {
        "Hardware" {
            $description = "First, we'll check whether your computer has Bluetooth hardware installed."
            $result = Get-BluetoothHardware
        }
        "Driver" {
            $description = "Now we'll check whether Windows reports any problems with your Bluetooth hardware."
            $result = Get-BluetoothDriver
        }
        "Service" {
            $description = "Finally, we'll check whether the Windows Bluetooth service is available."
            $result = Get-BluetoothService
        }
    }

    $panel.Controls.Add((New-Label $description 25 80 630 60 11 $script:Muted))
    $panel.Controls.Add((New-Label (Get-StatusText $result.Status) 25 160 630 35 15 (Get-StatusColor $result.Status) $true))
    $panel.Controls.Add((New-Label $result.Description 25 195 630 30 9 $script:Muted))

    $form.Controls.Add($panel)
    $script:Results += $result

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
    $failures = @($script:Results | Where-Object Status -eq "FAIL").Count
    $passes = @($script:Results | Where-Object Status -eq "PASS").Count
    $finalStatus = if ($failures -gt 0) { "FAIL" } elseif ($passes -gt 0) { "PASS" } else { "INCOMPLETE" }
    Write-PCDiagnosticsResult -Name "Bluetooth" -Status $finalStatus -Details "Guided check: $passes passing step(s), $failures failed step(s)."

    $form.Controls.Add((New-Label "Bluetooth Check Complete" 25 25 700 40 21 $script:White $true))
    $form.Controls.Add((New-Label "Here's a summary of your results." 28 70 700 25 10 $script:Muted))

    $top = 120

    foreach ($item in $script:Results) {
        $panel = New-Object System.Windows.Forms.Panel
        $panel.Location = New-Object System.Drawing.Point(25, $top)
        $panel.Size = New-Object System.Drawing.Size(700, 85)
        $panel.BackColor = $script:Panel

        $panel.Controls.Add((New-Label $item.Title 18 12 450 25 12 $script:White $true))
        $panel.Controls.Add((New-Label $item.Description 18 43 470 30 9 $script:Muted))
        $panel.Controls.Add((New-Label (Get-StatusText $item.Status) 510 28 170 30 9 (Get-StatusColor $item.Status) $true))

        $form.Controls.Add($panel)
        $top += 95
    }

    $again = New-Button "Start Again" 25 445 145 40 $script:Blue
    $again.Add_Click({ Start-GuidedCheck })
    $form.Controls.Add($again)

    $home = New-Button "Home" 185 445 120 40 $script:PanelLight
    $home.Add_Click({ Show-Home })
    $form.Controls.Add($home)

    $close = New-Button "Close" 585 445 140 40 $script:PanelLight
    $close.Add_Click({ $form.Close() })
    $form.Controls.Add($close)
}

# ------------------------------------------------------------
# Advanced Diagnostics
# ------------------------------------------------------------

function Show-Advanced {
    Clear-Screen

    $form.Controls.Add((New-Label "Advanced Bluetooth Diagnostics" 25 20 700 40 21 $script:White $true))
    $form.Controls.Add((New-Label "Detailed information for troubleshooting." 28 65 700 25 10 $script:Muted))

    $output = New-Object System.Windows.Forms.TextBox
    $output.Location = New-Object System.Drawing.Point(25, 105)
    $output.Size = New-Object System.Drawing.Size(700, 390)
    $output.Multiline = $true
    $output.ReadOnly = $true
    $output.ScrollBars = "Vertical"
    $output.WordWrap = $true
    $output.BackColor = [System.Drawing.Color]::FromArgb(18, 23, 33)
    $output.ForeColor = [System.Drawing.Color]::FromArgb(220, 230, 240)
    $output.Font = New-Object System.Drawing.Font("Consolas", 9)
    $output.Anchor = "Top, Bottom, Left, Right"
    $form.Controls.Add($output)

    $output.Text = "Collecting detailed Bluetooth information..."
    $form.Refresh()

    $lines = @()
    $lines += "PC DIAGNOSTICS - ADVANCED BLUETOOTH REPORT"
    $lines += "Generated: $(Get-Date)"
    $lines += "============================================================"
    $lines += ""

    # Adapter and device information
    $lines += "BLUETOOTH DEVICES"
    $lines += "------------------------------------------------------------"

    try {
        $devices = @(Get-PnpDevice -Class Bluetooth -ErrorAction Stop)

        if ($devices.Count -eq 0) {
            $lines += "No Bluetooth devices were returned by Windows."
        }

        foreach ($device in $devices) {
            $lines += ""
            $lines += "Name: $($device.FriendlyName)"
            $lines += "Status: $($device.Status)"
            $lines += "Class: $($device.Class)"
            $lines += "Instance ID: $($device.InstanceId)"

            try {
                $problemCode = Get-PnpDeviceProperty -InstanceId $device.InstanceId -KeyName "DEVPKEY_Device_ProblemCode" -ErrorAction Stop
                $lines += "Problem code: $($problemCode.Data)"
            }
            catch {
                $lines += "Problem code: Not available"
            }

            try {
                $hardwareIds = Get-PnpDeviceProperty -InstanceId $device.InstanceId -KeyName "DEVPKEY_Device_HardwareIds" -ErrorAction Stop
                $lines += "Hardware IDs:"
                foreach ($hardwareId in $hardwareIds.Data) {
                    $lines += "  $hardwareId"
                }
            }
            catch {
                $lines += "Hardware IDs: Not available"
            }
        }
    }
    catch {
        $lines += "Could not retrieve Bluetooth device information."
        $lines += "Details: $($_.Exception.Message)"
    }

    $lines += ""
    $lines += "DRIVER INFORMATION"
    $lines += "------------------------------------------------------------"

    try {
        $drivers = @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction Stop |
            Where-Object { $_.DeviceClass -eq "BLUETOOTH" })

        if ($drivers.Count -eq 0) {
            $lines += "No Bluetooth driver records were found."
        }

        foreach ($driver in $drivers) {
            $lines += ""
            $lines += "Device: $($driver.DeviceName)"
            $lines += "Manufacturer: $($driver.Manufacturer)"
            $lines += "Driver provider: $($driver.DriverProviderName)"
            $lines += "Driver version: $($driver.DriverVersion)"
            $lines += "Driver date: $($driver.DriverDate)"
            $lines += "INF name: $($driver.InfName)"
            $lines += "Device ID: $($driver.DeviceID)"
        }
    }
    catch {
        $lines += "Driver information unavailable."
        $lines += "Details: $($_.Exception.Message)"
    }

    $lines += ""
    $lines += "BLUETOOTH SERVICES"
    $lines += "------------------------------------------------------------"

    try {
        $service = Get-CimInstance Win32_Service -Filter "Name='bthserv'" -ErrorAction Stop

        if ($service) {
            $lines += "Display name: $($service.DisplayName)"
            $lines += "Service name: $($service.Name)"
            $lines += "State: $($service.State)"
            $lines += "Start mode: $($service.StartMode)"
            $lines += "Process ID: $($service.ProcessId)"
        }
        else {
            $lines += "Bluetooth Support Service was not found."
        }
    }
    catch {
        $lines += "Service information unavailable."
    }

    $lines += ""
    $lines += "ADDITIONAL WINDOWS INFORMATION"
    $lines += "------------------------------------------------------------"

    try {
        $os = Get-CimInstance Win32_OperatingSystem
        $computer = Get-CimInstance Win32_ComputerSystem

        $lines += "Computer: $($computer.Manufacturer) $($computer.Model)"
        $lines += "Windows: $($os.Caption)"
        $lines += "Version: $($os.Version)"
        $lines += "Build: $($os.BuildNumber)"
    }
    catch {
        $lines += "System information unavailable."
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
