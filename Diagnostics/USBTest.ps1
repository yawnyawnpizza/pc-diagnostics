
# ============================================================
# PC Diagnostics - USB Test
# Version 1.0
# Windows 10 / 11
# ============================================================

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Main application integration bridge (safe when run standalone).
. (Join-Path $PSScriptRoot 'Integration.ps1')
$script:PCDiagnosticsName = 'USB'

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
$script:AdvancedReport = ""

# ------------------------------------------------------------
# Main window
# ------------------------------------------------------------

$form = New-Object System.Windows.Forms.Form
$form.Text = "PC Diagnostics - USB"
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
# USB diagnostic engine
# ------------------------------------------------------------

function Get-USBDevices {
    try {
        return @(Get-PnpDevice -PresentOnly -ErrorAction Stop | Where-Object {
            $_.InstanceId -like "USB\*" -or
            $_.InstanceId -like "USBSTOR\*" -or
            $_.InstanceId -like "HID\VID_*" -or
            $_.InstanceId -like "PCI\*USB*" -or
            $_.Class -eq "USB"
        })
    }
    catch {
        return @()
    }
}

function Get-USBControllers {
    try {
        return @(Get-PnpDevice -Class USB -ErrorAction Stop | Where-Object {
            $_.FriendlyName -match "Host Controller|Root Hub|USB Hub|Generic Hub|USB xHCI"
        })
    }
    catch {
        return @()
    }
}

function Get-USBDeviceCheck {
    $devices = @(Get-USBDevices)

    if ($devices.Count -eq 0) {
        return [PSCustomObject]@{
            Title = "Connected USB devices"
            Description = "Windows did not identify any connected USB devices."
            Status = "INFO"
            Detail = "No devices detected."
        }
    }

    $problems = @($devices | Where-Object { $_.Status -ne "OK" })

    if ($problems.Count -gt 0) {
        return [PSCustomObject]@{
            Title = "Connected USB devices"
            Description = "Windows detected USB devices with reported problems."
            Status = "FAIL"
            Detail = "$($problems.Count) device(s) reporting problems."
        }
    }

    return [PSCustomObject]@{
        Title = "Connected USB devices"
        Description = "Windows reports that the detected USB devices are working."
        Status = "PASS"
        Detail = "$($devices.Count) device(s) detected."
    }
}

function Get-USBControllerCheck {
    $controllers = @(Get-USBControllers)

    if ($controllers.Count -eq 0) {
        return [PSCustomObject]@{
            Title = "USB controllers and hubs"
            Description = "Windows could not identify USB controllers or hubs."
            Status = "INFO"
            Detail = "No controllers found."
        }
    }

    $problems = @($controllers | Where-Object { $_.Status -ne "OK" })

    if ($problems.Count -gt 0) {
        return [PSCustomObject]@{
            Title = "USB controllers and hubs"
            Description = "Windows reports a problem with one or more USB components."
            Status = "FAIL"
            Detail = "$($problems.Count) component(s) reporting problems."
        }
    }

    return [PSCustomObject]@{
        Title = "USB controllers and hubs"
        Description = "Windows reports that the detected USB controllers and hubs are working."
        Status = "PASS"
        Detail = "$($controllers.Count) component(s) detected."
    }
}

function Get-USBDriverCheck {
    try {
        $devices = @(Get-USBDevices)

        if ($devices.Count -eq 0) {
            return [PSCustomObject]@{
                Title = "USB device status"
                Description = "No connected USB devices were available to check."
                Status = "INFO"
                Detail = "No devices available."
            }
        }

        $problems = @($devices | Where-Object { $_.Status -ne "OK" })

        if ($problems.Count -gt 0) {
            return [PSCustomObject]@{
                Title = "USB device status"
                Description = "Some connected USB devices are reporting errors."
                Status = "FAIL"
                Detail = "$($problems.Count) device(s) need attention."
            }
        }

        return [PSCustomObject]@{
            Title = "USB device status"
            Description = "No device problems were reported by Windows."
            Status = "PASS"
            Detail = "All detected devices report OK."
        }
    }
    catch {
        return [PSCustomObject]@{
            Title = "USB device status"
            Description = "Windows could not check USB device status."
            Status = "INFO"
            Detail = "Check unavailable."
        }
    }
}

function Get-AllUSBResults {
    return @(
        Get-USBDeviceCheck
        Get-USBControllerCheck
        Get-USBDriverCheck
    )
}

# ------------------------------------------------------------
# Welcome screen
# ------------------------------------------------------------

function Show-Home {
    Clear-Screen

    $form.Controls.Add((New-Label "USB Diagnostics" 30 25 700 45 23 $script:White $true))
    $form.Controls.Add((New-Label "Choose how you'd like to test your USB system." 33 75 700 30 11 $script:Muted))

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

    $form.Controls.Add((New-Label "Automatically checks connected USB devices." 45 230 300 35 9 $script:Muted))
    $form.Controls.Add((New-Label "Explains each check one step at a time." 385 230 300 35 9 $script:Muted))
    $form.Controls.Add((New-Label "Detailed hardware, device, and driver information." 45 370 640 35 10 $script:Muted))

    $close = New-Button "Close" 570 525 115 38 $script:PanelLight
    $close.Add_Click({ $form.Close() })
    $form.Controls.Add($close)
}

# ------------------------------------------------------------
# Quick Check
# ------------------------------------------------------------

function Show-QuickCheck {
    Clear-Screen

    $form.Controls.Add((New-Label "USB Quick Check" 25 20 700 40 21 $script:White $true))
    $form.Controls.Add((New-Label "Checking your USB system..." 28 65 700 25 10 $script:Muted))

    $form.Refresh()
    $script:Results = @(Get-AllUSBResults)

    $failures = @($script:Results | Where-Object Status -eq "FAIL").Count
    $passes = @($script:Results | Where-Object Status -eq "PASS").Count
    $finalStatus = if ($failures -gt 0) { "FAIL" } elseif ($passes -gt 0) { "PASS" } else { "INCOMPLETE" }
    Write-PCDiagnosticsResult -Name "USB" -Status $finalStatus -Details "Quick check: $passes passing check(s), $failures failed check(s)."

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
        $overall = "Some USB checks need attention."
        $overallColor = $script:Red
    }
    elseif ($passes -gt 0) {
        $overall = "Your USB checks are complete."
        $overallColor = $script:Green
    }
    else {
        $overall = "USB could not be fully confirmed."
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
        @{ Name = "Connected USB devices"; Function = "Devices" },
        @{ Name = "USB controllers and hubs"; Function = "Controllers" },
        @{ Name = "USB device status"; Function = "Drivers" }
    )

    if ($script:GuidedIndex -ge $tests.Count) {
        Show-GuidedSummary
        return
    }

    $current = $tests[$script:GuidedIndex]

    $form.Controls.Add((New-Label "Guided USB Check" 25 20 700 40 21 $script:White $true))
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
        "Devices" {
            $description = "First, we'll look for USB devices currently connected to your computer."
            $result = Get-USBDeviceCheck
        }
        "Controllers" {
            $description = "Next, we'll check whether Windows reports any problems with USB controllers and hubs."
            $result = Get-USBControllerCheck
        }
        "Drivers" {
            $description = "Finally, we'll check whether Windows reports problems with connected USB devices."
            $result = Get-USBDriverCheck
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
    Write-PCDiagnosticsResult -Name "USB" -Status $finalStatus -Details "Guided check: $passes passing step(s), $failures failed step(s)."

    $form.Controls.Add((New-Label "USB Check Complete" 25 25 700 40 21 $script:White $true))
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

    $form.Controls.Add((New-Label "Advanced USB Diagnostics" 25 20 700 40 21 $script:White $true))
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

    $output.Text = "Collecting detailed USB information..."
    $form.Refresh()

    $lines = @()
    $lines += "PC DIAGNOSTICS - ADVANCED USB REPORT"
    $lines += "Generated: $(Get-Date)"
    $lines += "============================================================"
    $lines += ""

    # USB devices
    $lines += "CONNECTED USB DEVICES"
    $lines += "------------------------------------------------------------"

    try {
        $devices = @(Get-USBDevices)

        if ($devices.Count -eq 0) {
            $lines += "No present USB devices were identified."
        }

        foreach ($device in $devices) {
            $lines += ""
            $lines += "Name: $($device.FriendlyName)"
            $lines += "Status: $($device.Status)"
            $lines += "Class: $($device.Class)"
            $lines += "Instance ID: $($device.InstanceId)"

            try {
                $problem = Get-PnpDeviceProperty -InstanceId $device.InstanceId -KeyName "DEVPKEY_Device_ProblemCode" -ErrorAction Stop
                $lines += "Problem code: $($problem.Data)"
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
        $lines += "USB device information unavailable."
    }

    # USB controllers
    $lines += ""
    $lines += "USB CONTROLLERS AND HUBS"
    $lines += "------------------------------------------------------------"

    try {
        $controllers = @(Get-USBControllers)

        if ($controllers.Count -eq 0) {
            $lines += "No controllers or hubs were identified."
        }

        foreach ($controller in $controllers) {
            $lines += ""
            $lines += "Name: $($controller.FriendlyName)"
            $lines += "Status: $($controller.Status)"
            $lines += "Instance ID: $($controller.InstanceId)"
        }
    }
    catch {
        $lines += "Controller information unavailable."
    }

    # Driver information
    $lines += ""
    $lines += "USB DRIVER INFORMATION"
    $lines += "------------------------------------------------------------"

    try {
        $drivers = @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction Stop |
            Where-Object {
                $_.DeviceID -like "USB\*" -or
                $_.DeviceID -like "USBSTOR\*"
            })

        if ($drivers.Count -eq 0) {
            $lines += "No USB driver records were found."
        }

        foreach ($driver in $drivers) {
            $lines += ""
            $lines += "Device: $($driver.DeviceName)"
            $lines += "Manufacturer: $($driver.Manufacturer)"
            $lines += "Provider: $($driver.DriverProviderName)"
            $lines += "Version: $($driver.DriverVersion)"
            $lines += "Date: $($driver.DriverDate)"
            $lines += "INF: $($driver.InfName)"
            $lines += "Device ID: $($driver.DeviceID)"
        }
    }
    catch {
        $lines += "Driver information unavailable."
    }

    # System information
    $lines += ""
    $lines += "SYSTEM INFORMATION"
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
