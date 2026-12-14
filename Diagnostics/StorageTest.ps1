
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

[System.Windows.Forms.Application]::EnableVisualStyles()

# ============================================================
# Storage Diagnostics v1.0
# Read-only Windows storage diagnostic
# ============================================================

# Main application integration bridge (safe when run standalone).
. (Join-Path $PSScriptRoot 'Integration.ps1')
$script:PCDiagnosticsName = 'Storage'

$script:Drives = @()
$script:Results = @()

$script:Form = New-Object System.Windows.Forms.Form
$script:Form.Text = "Storage Diagnostics"
$script:Form.Size = New-Object System.Drawing.Size(850,680)
$script:Form.MinimumSize = New-Object System.Drawing.Size(850,680)
$script:Form.StartPosition = "CenterScreen"
$script:Form.BackColor = [System.Drawing.Color]::FromArgb(22,27,36)
$script:Form.ForeColor = [System.Drawing.Color]::White
$script:Form.Font = New-Object System.Drawing.Font("Segoe UI",10)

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

function Get-StorageData {
    $script:Drives = @()
    $script:Results = @()

    try {
        $physical = @(Get-PhysicalDisk -ErrorAction Stop)
    }
    catch {
        $physical = @()
    }

    $physicalDisks = @()
    try {
        $physicalDisks = @(Get-CimInstance Win32_DiskDrive -ErrorAction Stop)
    }
    catch {}

    $logicalDisks = @()
    try {
        $logicalDisks = @(Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" -ErrorAction Stop)
    }
    catch {}

    foreach ($disk in $physicalDisks) {
        $health = "Not Available"
        $operational = "Not Available"
        $size = [double]$disk.Size

        $matching = $physical | Where-Object {
            $_.FriendlyName -eq $disk.Model -or
            $_.SerialNumber -eq $disk.SerialNumber
        } | Select-Object -First 1

        if ($matching) {
            $health = [string]$matching.HealthStatus
            $operational = ($matching.OperationalStatus -join ", ")
        }

        $script:Drives += [PSCustomObject]@{
            Model = $disk.Model
            Interface = $disk.InterfaceType
            MediaType = if ($matching -and $matching.MediaType) {
                [string]$matching.MediaType
            } else { "Not Available" }
            SizeGB = [math]::Round($size / 1GB,2)
            Health = $health
            Operational = $operational
            DeviceID = $disk.DeviceID
            Status = $disk.Status
            Serial = $disk.SerialNumber
        }
    }

    foreach ($drive in $logicalDisks) {
        $total = [double]$drive.Size
        $free = [double]$drive.FreeSpace

        $usedPercent = if ($total -gt 0) {
            [math]::Round((($total-$free)/$total)*100,1)
        } else { 0 }

        $script:Results += [PSCustomObject]@{
            Drive = $drive.DeviceID
            Label = $drive.VolumeName
            FileSystem = $drive.FileSystem
            TotalGB = [math]::Round($total/1GB,2)
            FreeGB = [math]::Round($free/1GB,2)
            UsedPercent = $usedPercent
        }
    }
}

function Show-Home {
    $script:Form.Controls.Clear()

    $script:Form.Controls.Add((New-Label "Storage Diagnostics" 30 25 750 45 24))
    $script:Form.Controls.Add((New-Label "Check your drives and available storage space." 32 75 750 30 11 "Silver"))

    $script:Form.Controls.Add((New-Button "Quick Check" 55 155 220 65 {
        Run-Quick
    }))

    $script:Form.Controls.Add((New-Button "Guided Check" 310 155 220 65 {
        Run-Guided
    }))

    $script:Form.Controls.Add((New-Button "Advanced Diagnostics" 565 155 220 65 {
        Run-Advanced
    }))

    $script:Form.Controls.Add((New-Label "What will be checked?" 55 285 700 35 15))

    $items = @(
        "Connected storage drives",
        "Drive health information reported by Windows",
        "Available storage space",
        "Drive capacity and file system",
        "Technical drive information"
    )

    $y = 335
    foreach ($item in $items) {
        $script:Form.Controls.Add((New-Label ([char]0x2022 + "  " + $item) 75 $y 700 30 11 "Silver"))
        $y += 38
    }

    $script:Form.Controls.Add((New-Label "This diagnostic is read-only. It will not change or erase your data." 55 555 730 35 10 "LightGreen"))
}

function Get-OverallStatus {
    $issues = @()
    $warnings = @()

    if ($script:Drives.Count -eq 0) {
        return "No physical drives detected"
    }

    foreach ($disk in $script:Drives) {
        if ($disk.Health -eq "Unhealthy" -or $disk.Health -eq "Lost Communication") {
            $issues += $disk.Model
        }
        elseif ($disk.Health -eq "Warning" -or $disk.Status -ne "OK") {
            $warnings += $disk.Model
        }
    }

    if ($issues.Count -gt 0) {
        return "Attention Required"
    }

    if ($warnings.Count -gt 0) {
        return "Check Recommended"
    }

    return "Checks Completed"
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
        if ($line -match "PASS") { $color = "LightGreen" }
        elseif ($line -match "WARNING|Attention|FAIL") { $color = "Orange" }
        elseif ($line -match "Not Available|Not detected") { $color = "Silver" }

        $label = New-Label $line 15 $y 720 42 10 $color
        $panel.Controls.Add($label)
        $y += 43
    }

    $script:Form.Controls.Add($panel)

    $script:Form.Controls.Add((New-Button "Back" 30 585 130 40 {
        Show-Home
    }))

    $script:Form.Controls.Add((New-Button "Refresh" 175 585 130 40 {
        Get-StorageData
        Run-Quick
    }))
}

function Run-Quick {
    Get-StorageData

    $lines = @()
    $lines += "OVERALL RESULT: $(Get-OverallStatus)"
    $lines += ""

    if ($script:Drives.Count -eq 0) {
        $lines += "WARNING: No physical storage drives could be detected."
    }

    foreach ($disk in $script:Drives) {
        $lines += "DRIVE: $($disk.Model)"
        $lines += "Capacity: $($disk.SizeGB) GB"

        if ($disk.Health -eq "Healthy") {
            $lines += "PASS: Drive health reported as healthy"
        }
        elseif ($disk.Health -eq "Warning" -or $disk.Health -eq "Unhealthy") {
            $lines += "WARNING: Drive health reports $($disk.Health)"
        }
        else {
            $lines += "Not Available: Drive health information"
        }

        $lines += "Reported status: $($disk.Status)"
        $lines += ""
    }

    foreach ($volume in $script:Results) {
        $lines += "$($volume.Drive) - $($volume.Label)"
        $lines += "Free space: $($volume.FreeGB) GB of $($volume.TotalGB) GB"

        if ($volume.UsedPercent -ge 95) {
            $lines += "WARNING: Storage space is almost full"
        }
        elseif ($volume.UsedPercent -ge 85) {
            $lines += "WARNING: Storage space is getting low"
        }
        else {
            $lines += "PASS: Available storage space"
        }

        $lines += ""
    }

    $overall = Get-OverallStatus
    $finalStatus = if ($overall -eq "Attention Required" -or $overall -eq "Check Recommended") { "FAIL" } elseif ($overall -eq "No physical drives detected") { "INCOMPLETE" } else { "PASS" }
    Write-PCDiagnosticsResult -Name "Storage" -Status $finalStatus -Details "Quick check: $overall."
    Show-Report "Quick Storage Check" $lines
}

function Run-Guided {
    Get-StorageData

    $steps = @()
    $steps += "Step 1 of 3 - Physical drives"
    if ($script:Drives.Count -gt 0) {
        $steps += "PASS: Found $($script:Drives.Count) physical drive(s)"
    } else {
        $steps += "WARNING: No physical drives detected"
    }

    $steps += ""
    $steps += "Step 2 of 3 - Drive health"

    foreach ($disk in $script:Drives) {
        if ($disk.Health -eq "Healthy") {
            $steps += "PASS: $($disk.Model)"
        }
        elseif ($disk.Health -eq "Warning" -or $disk.Health -eq "Unhealthy") {
            $steps += "WARNING: $($disk.Model) - $($disk.Health)"
        }
        else {
            $steps += "Not Available: $($disk.Model) health"
        }
    }

    $steps += ""
    $steps += "Step 3 of 3 - Storage space"

    foreach ($volume in $script:Results) {
        if ($volume.UsedPercent -ge 95) {
            $steps += "WARNING: $($volume.Drive) is almost full"
        } else {
            $steps += "PASS: $($volume.Drive) has $($volume.FreeGB) GB free"
        }
    }

    $overall = Get-OverallStatus
    $finalStatus = if ($overall -eq "Attention Required" -or $overall -eq "Check Recommended") { "FAIL" } elseif ($overall -eq "No physical drives detected") { "INCOMPLETE" } else { "PASS" }
    Write-PCDiagnosticsResult -Name "Storage" -Status $finalStatus -Details "Guided check: $overall."
    Show-Report "Guided Storage Check" $steps
}

function Run-Advanced {
    Get-StorageData

    $lines = @()
    $lines += "ADVANCED STORAGE REPORT"
    $lines += "Generated: $(Get-Date)"
    $lines += "Computer: $env:COMPUTERNAME"
    $lines += ""

    $lines += "PHYSICAL DRIVES"
    foreach ($disk in $script:Drives) {
        $lines += "----------------------------------------"
        $lines += "Model: $($disk.Model)"
        $lines += "Capacity: $($disk.SizeGB) GB"
        $lines += "Interface: $($disk.Interface)"
        $lines += "Media type: $($disk.MediaType)"
        $lines += "Health: $($disk.Health)"
        $lines += "Operational status: $($disk.Operational)"
        $lines += "Windows status: $($disk.Status)"
        $lines += "Device ID: $($disk.DeviceID)"
        $lines += "Serial number: $($disk.Serial)"
    }

    $lines += ""
    $lines += "LOGICAL VOLUMES"

    foreach ($volume in $script:Results) {
        $lines += "----------------------------------------"
        $lines += "Drive: $($volume.Drive)"
        $lines += "Label: $($volume.Label)"
        $lines += "File system: $($volume.FileSystem)"
        $lines += "Total: $($volume.TotalGB) GB"
        $lines += "Free: $($volume.FreeGB) GB"
        $lines += "Used: $($volume.UsedPercent)%"
    }

    $lines += ""
    $lines += "NOTES"
    $lines += "This report reads information exposed by Windows."
    $lines += "Not all storage controllers provide health information."
    $lines += "This test does not perform a surface scan or write test."

    Show-Report "Advanced Storage Diagnostics" $lines
}

Show-Home
[void]$script:Form.ShowDialog()
