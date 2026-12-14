
# PC Diagnostics - Internet Test
# Version 1.2
# Compatible with Windows 10 and 11
# No external dependencies

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Main application integration bridge (safe when run standalone).
. (Join-Path $PSScriptRoot 'Integration.ps1')
$script:PCDiagnosticsName = 'Internet'

$ErrorActionPreference = "SilentlyContinue"

# -------------------------------
# Window
# -------------------------------

$form = New-Object System.Windows.Forms.Form
$form.Text = "PC Diagnostics - Internet Diagnostics"
$form.Size = New-Object System.Drawing.Size(850, 680)
$form.MinimumSize = New-Object System.Drawing.Size(750, 600)
$form.StartPosition = "CenterScreen"
$form.BackColor = [System.Drawing.Color]::FromArgb(25, 32, 45)
$form.ForeColor = [System.Drawing.Color]::White
$form.Font = New-Object System.Drawing.Font("Segoe UI", 10)

$header = New-Object System.Windows.Forms.Label
$header.Text = "Internet Diagnostics"
$header.Location = New-Object System.Drawing.Point(22, 15)
$header.Size = New-Object System.Drawing.Size(600, 38)
$header.Font = New-Object System.Drawing.Font(
    "Segoe UI", 20, [System.Drawing.FontStyle]::Bold
)
$form.Controls.Add($header)

$subtitle = New-Object System.Windows.Forms.Label
$subtitle.Text = "Test your network adapter, connection and internet access."
$subtitle.Location = New-Object System.Drawing.Point(24, 55)
$subtitle.Size = New-Object System.Drawing.Size(700, 25)
$subtitle.ForeColor = [System.Drawing.Color]::Silver
$form.Controls.Add($subtitle)

# -------------------------------
# Results area
# -------------------------------

$results = New-Object System.Windows.Forms.Panel
$results.Location = New-Object System.Drawing.Point(22, 100)
$results.Size = New-Object System.Drawing.Size(790, 440)
$results.BackColor = [System.Drawing.Color]::FromArgb(35, 44, 60)
$results.BorderStyle = "FixedSingle"
$results.AutoScroll = $true
$results.AutoScrollMinSize = New-Object System.Drawing.Size(0, 520)
$form.Controls.Add($results)

$script:resultLabels = @{}

function Add-ResultRow {
    param(
        [string]$Key,
        [string]$Title,
        [int]$Y
    )

    $name = New-Object System.Windows.Forms.Label
    $name.Text = $Title
    $name.Location = New-Object System.Drawing.Point(18, $Y)
    $name.Size = New-Object System.Drawing.Size(190, 27)
    $name.ForeColor = [System.Drawing.Color]::LightGray
    $results.Controls.Add($name)

    $value = New-Object System.Windows.Forms.Label
    $value.Text = "Not tested"
    $value.Location = New-Object System.Drawing.Point(215, $Y)
    $value.Size = New-Object System.Drawing.Size(530, 40)
    $value.ForeColor = [System.Drawing.Color]::White
    $results.Controls.Add($value)

    $script:resultLabels[$Key] = $value
}

Add-ResultRow "Adapter" "Network Adapter" 18
Add-ResultRow "Type" "Connection Type" 68
Add-ResultRow "Status" "Connection Status" 118
Add-ResultRow "SSID" "Wi-Fi Network" 168
Add-ResultRow "Speed" "Link Speed" 218
Add-ResultRow "IP" "IP Address" 268
Add-ResultRow "Gateway" "Default Gateway" 318
Add-ResultRow "DNS" "DNS Resolution" 368
Add-ResultRow "Internet" "Internet Access" 418
Add-ResultRow "Latency" "Latency" 468

# -------------------------------
# Status
# -------------------------------

$status = New-Object System.Windows.Forms.Label
$status.Text = "Ready to test."
$status.Location = New-Object System.Drawing.Point(22, 550)
$status.Size = New-Object System.Drawing.Size(550, 28)
$status.ForeColor = [System.Drawing.Color]::LightSkyBlue
$form.Controls.Add($status)

# -------------------------------
# Buttons
# -------------------------------

$testButton = New-Object System.Windows.Forms.Button
$testButton.Text = "Run Diagnostics"
$testButton.Location = New-Object System.Drawing.Point(22, 590)
$testButton.Size = New-Object System.Drawing.Size(160, 38)
$testButton.BackColor = [System.Drawing.Color]::FromArgb(35, 125, 85)
$testButton.ForeColor = [System.Drawing.Color]::White
$testButton.FlatStyle = "Flat"
$form.Controls.Add($testButton)

$copyButton = New-Object System.Windows.Forms.Button
$copyButton.Text = "Copy Results"
$copyButton.Location = New-Object System.Drawing.Point(192, 590)
$copyButton.Size = New-Object System.Drawing.Size(130, 38)
$copyButton.BackColor = [System.Drawing.Color]::FromArgb(55, 75, 105)
$copyButton.ForeColor = [System.Drawing.Color]::White
$copyButton.FlatStyle = "Flat"
$copyButton.Enabled = $false
$form.Controls.Add($copyButton)

# -------------------------------
# Helper functions
# -------------------------------

function Set-Result {
    param(
        [string]$Key,
        [string]$Value,
        [string]$Color = "White"
    )

    $script:resultLabels[$Key].Text = $Value
    $script:resultLabels[$Key].ForeColor =
        [System.Drawing.Color]::$Color
}

function Get-InternetAdapter {

    $adapters = @(
        Get-NetAdapter -Physical |
        Where-Object { $_.Status -eq "Up" }
    )

    if ($adapters.Count -eq 0) {
        return $null
    }

    return $adapters[0]
}

# -------------------------------
# Diagnostics
# -------------------------------

$testButton.Add_Click({

    $testButton.Enabled = $false
    $copyButton.Enabled = $false

    $status.Text = "Running diagnostics..."
    $status.ForeColor = [System.Drawing.Color]::LightSkyBlue

    $form.Refresh()

    foreach ($key in $script:resultLabels.Keys) {
        Set-Result $key "Testing..." "Silver"
    }

    # Find active adapter
    $adapter = Get-InternetAdapter

    if ($null -eq $adapter) {

        Set-Result "Adapter" "No active physical network adapter found" "OrangeRed"
        Set-Result "Type" "Unknown" "OrangeRed"
        Set-Result "Status" "Disconnected" "OrangeRed"

        foreach ($key in @("SSID","Speed","IP","Gateway","DNS","Internet","Latency")) {
            Set-Result $key "Unavailable" "Gray"
        }

        Write-PCDiagnosticsResult -Name "Internet" -Status FAIL -Details "No active physical network adapter was found."
        $status.Text = "Diagnostics completed - No active adapter."
        $testButton.Enabled = $true
        return
    }

    # Network adapter
    Set-Result "Adapter" $adapter.Name "LightGreen"

    # Connection type
    $connectionType = "Unknown"

    if ($adapter.Name -match "Wi-Fi|Wireless|WLAN") {
        $connectionType = "Wi-Fi"
    }
    elseif ($adapter.Name -match "Ethernet") {
        $connectionType = "Ethernet"
    }

    Set-Result "Type" $connectionType "LightGreen"

    # Connection status
    Set-Result "Status" "Connected" "LightGreen"

    # Link speed
    if ($adapter.LinkSpeed) {
        Set-Result "Speed" $adapter.LinkSpeed "LightGreen"
    }
    else {
        Set-Result "Speed" "Unavailable" "Gray"
    }

    # Wi-Fi SSID
    if ($connectionType -eq "Wi-Fi") {

        $wifi = netsh wlan show interfaces

        $ssidLine = $wifi |
            Where-Object { $_ -match "^\s*SSID\s*:" } |
            Select-Object -First 1

        if ($ssidLine) {
            $ssid = ($ssidLine -split ":", 2)[1].Trim()
            Set-Result "SSID" $ssid "LightGreen"
        }
        else {
            Set-Result "SSID" "SSID unavailable" "Orange"
        }

    }
    else {
        Set-Result "SSID" "Not applicable - Ethernet" "Silver"
    }

    # IP address and gateway
    $ipConfig = Get-NetIPConfiguration -InterfaceIndex $adapter.ifIndex

    $ipv4 = $ipConfig.IPv4Address |
        Select-Object -First 1

    if ($ipv4) {
        Set-Result "IP" $ipv4.IPAddress "LightGreen"
    }
    else {
        Set-Result "IP" "No IPv4 address" "OrangeRed"
    }

    $gateway = $ipConfig.IPv4DefaultGateway |
        Select-Object -First 1

    if ($gateway) {
        Set-Result "Gateway" $gateway.NextHop "LightGreen"
    }
    else {
        Set-Result "Gateway" "No default gateway" "OrangeRed"
    }

    # DNS resolution
    $dnsSuccess = $false

    try {
        Resolve-DnsName "www.microsoft.com" -DnsOnly -ErrorAction Stop |
            Out-Null

        $dnsSuccess = $true
    }
    catch {}

    if ($dnsSuccess) {
        Set-Result "DNS" "Working" "LightGreen"
    }
    else {
        Set-Result "DNS" "Failed" "OrangeRed"
    }

    # Internet connectivity
    # Tests external network reachability

    $internetSuccess = $false

    try {
        $response = Test-Connection `
            -ComputerName "8.8.8.8" `
            -Count 2 `
            -ErrorAction Stop

        if ($response.Count -gt 0) {
            $internetSuccess = $true
        }
    }
    catch {}

    if ($internetSuccess) {
        Set-Result "Internet" "Internet connection available" "LightGreen"
    }
    else {
        Set-Result "Internet" "No internet connection detected" "OrangeRed"
    }

    # Latency
    try {

        $ping = Test-Connection `
            -ComputerName "www.microsoft.com" `
            -Count 1 `
            -ErrorAction Stop

        Set-Result "Latency" "$($ping.ResponseTime) ms" "LightGreen"

    }
    catch {
        Set-Result "Latency" "Ping failed or blocked" "Orange"
    }

    # Complete
    $criticalFailure = ($script:resultLabels["Status"].Text -eq "Disconnected" -or
                        $script:resultLabels["DNS"].Text -eq "Failed" -or
                        $script:resultLabels["Internet"].Text -eq "No internet connection detected")
    $finalStatus = if ($criticalFailure) { "FAIL" } else { "PASS" }
    $detail = "Connection: $($script:resultLabels['Status'].Text); DNS: $($script:resultLabels['DNS'].Text); Internet: $($script:resultLabels['Internet'].Text)."
    Write-PCDiagnosticsResult -Name "Internet" -Status $finalStatus -Details $detail

    $status.Text = "Diagnostics completed."
    $status.ForeColor = [System.Drawing.Color]::LightGreen

    $testButton.Enabled = $true
    $copyButton.Enabled = $true
})

# -------------------------------
# Copy results
# -------------------------------

$copyButton.Add_Click({

    $output = @(
        "PC Diagnostics - Internet Test"
        "Date: $(Get-Date)"
        ""
    )

    foreach ($key in $script:resultLabels.Keys) {
        $output += "$key : $($script:resultLabels[$key].Text)"
    }

    [System.Windows.Forms.Clipboard]::SetText(
        ($output -join "`r`n")
    )

    $status.Text = "Results copied to clipboard."
})

# -------------------------------
# Show window
# -------------------------------

[void]$form.ShowDialog()
