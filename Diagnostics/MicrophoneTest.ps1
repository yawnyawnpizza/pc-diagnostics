
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Windows Multimedia API
if (-not ("MicrophoneMCI" -as [type])) {
    Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Runtime.InteropServices;

public static class MicrophoneMCI
{
    [DllImport("winmm.dll", CharSet = CharSet.Auto)]
    public static extern int mciSendString(
        string command,
        StringBuilder returnValue,
        int returnLength,
        IntPtr callback
    );

    [DllImport("winmm.dll", CharSet = CharSet.Auto)]
    public static extern bool mciGetErrorString(
        int errorCode,
        StringBuilder errorText,
        int errorTextSize
    );
}
"@
}

[System.Windows.Forms.Application]::EnableVisualStyles()

# Main application integration bridge (safe when run standalone).
. (Join-Path $PSScriptRoot 'Integration.ps1')
$script:PCDiagnosticsName = 'Microphone'

# ==========================================
# STATE
# ==========================================

$script:Recording = $false
$script:HasRecording = $false
$script:RecordingPath = Join-Path $env:TEMP "PCDiagnostics_Microphone.wav"
$script:Duration = 5
$script:Stopwatch = $null
$script:Player = $null
$script:Results = "Not tested"

# ==========================================
# MCI HELPER
# ==========================================

function Invoke-MCI {
    param([string]$Command)

    $errorCode = [MicrophoneMCI]::mciSendString(
        $Command,
        $null,
        0,
        [IntPtr]::Zero
    )

    if ($errorCode -ne 0) {
        $errorText = New-Object System.Text.StringBuilder 256

        [void][MicrophoneMCI]::mciGetErrorString(
            $errorCode,
            $errorText,
            $errorText.Capacity
        )

        throw $errorText.ToString()
    }
}

# ==========================================
# AUDIO FUNCTIONS
# ==========================================

function Stop-Playback {
    if ($script:Player) {
        try {
            $script:Player.Stop()
            $script:Player.Dispose()
        }
        catch {}

        $script:Player = $null
    }
}

function Stop-Recording {
    if (-not $script:Recording) {
        return
    }

    $script:Timer.Stop()

    try {
        Invoke-MCI "stop mic"
        Invoke-MCI "save mic `"$script:RecordingPath`""
        Invoke-MCI "close mic"

        $script:Recording = $false
        $script:HasRecording = Test-Path $script:RecordingPath

        if ($script:HasRecording) {
            $script:StatusLabel.Text = "Recording complete. You can play it back."
            $script:StatusLabel.ForeColor = [System.Drawing.Color]::LightGreen
            $script:PlaybackButton.Enabled = $true
            $script:PassButton.Enabled = $true
            $script:FailButton.Enabled = $true
        }
        else {
            $script:StatusLabel.Text = "Recording file was not created."
            $script:StatusLabel.ForeColor = [System.Drawing.Color]::Tomato
        }

        $script:RecordButton.Enabled = $true
        $script:StopButton.Enabled = $false
    }
    catch {
        $script:Recording = $false

        try {
            Invoke-MCI "close mic"
        }
        catch {}

        $script:StatusLabel.Text = "Recording error: $($_.Exception.Message)"
        $script:StatusLabel.ForeColor = [System.Drawing.Color]::Tomato

        $script:RecordButton.Enabled = $true
        $script:StopButton.Enabled = $false
    }
}

function Start-Recording {
    Stop-Playback

    if (Test-Path $script:RecordingPath) {
        Remove-Item $script:RecordingPath -Force
    }

    try {
        Invoke-MCI "open new type waveaudio alias mic"
        Invoke-MCI "set mic time format ms"
        Invoke-MCI "record mic"

        $script:Recording = $true
        $script:HasRecording = $false
        $script:Stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

        $script:RecordButton.Enabled = $false
        $script:StopButton.Enabled = $true
        $script:PlaybackButton.Enabled = $false
        $script:PassButton.Enabled = $false
        $script:FailButton.Enabled = $false

        $script:ProgressBar.Value = 0
        $script:StatusLabel.Text = "Recording... Speak into your microphone."
        $script:StatusLabel.ForeColor = [System.Drawing.Color]::DeepSkyBlue

        $script:Timer.Start()
    }
    catch {
        try {
            Invoke-MCI "close mic"
        }
        catch {}

        $script:StatusLabel.Text = "Could not start recording: $($_.Exception.Message)"
        $script:StatusLabel.ForeColor = [System.Drawing.Color]::Tomato
    }
}

function Play-Recording {
    Stop-Playback

    if (-not (Test-Path $script:RecordingPath)) {
        $script:StatusLabel.Text = "No recording available."
        return
    }

    try {
        $script:Player = New-Object System.Media.SoundPlayer($script:RecordingPath)
        $script:Player.Load()
        $script:Player.Play()

        $script:StatusLabel.Text = "Playing your recording..."
        $script:StatusLabel.ForeColor = [System.Drawing.Color]::DeepSkyBlue
    }
    catch {
        $script:StatusLabel.Text = "Playback error: $($_.Exception.Message)"
        $script:StatusLabel.ForeColor = [System.Drawing.Color]::Tomato
    }
}

# ==========================================
# BUTTON CREATOR
# ==========================================

function New-Button {
    param(
        [string]$Text,
        [int]$X,
        [int]$Y,
        [int]$Width,
        [int]$Height,
        [System.Drawing.Color]$Color
    )

    $button = New-Object System.Windows.Forms.Button
    $button.Text = $Text
    $button.Location = New-Object System.Drawing.Point($X, $Y)
    $button.Size = New-Object System.Drawing.Size($Width, $Height)
    $button.BackColor = $Color
    $button.ForeColor = [System.Drawing.Color]::White
    $button.FlatStyle = "Flat"
    $button.FlatAppearance.BorderSize = 0
    $button.Font = New-Object System.Drawing.Font(
        "Segoe UI", 10, [System.Drawing.FontStyle]::Bold
    )

    return $button
}

# ==========================================
# WINDOW
# ==========================================

$form = New-Object System.Windows.Forms.Form
$form.Text = "PC Diagnostics - Microphone Test"
$form.Size = New-Object System.Drawing.Size(800, 590)
$form.MinimumSize = New-Object System.Drawing.Size(800, 590)
$form.MaximumSize = New-Object System.Drawing.Size(800, 590)
$form.StartPosition = "CenterScreen"
$form.BackColor = [System.Drawing.Color]::FromArgb(15, 23, 42)
$form.ForeColor = [System.Drawing.Color]::White
$form.Font = New-Object System.Drawing.Font("Segoe UI", 10)

# ==========================================
# TITLE
# ==========================================

$title = New-Object System.Windows.Forms.Label
$title.Text = "Microphone Diagnostics"
$title.Location = New-Object System.Drawing.Point(25, 20)
$title.Size = New-Object System.Drawing.Size(700, 45)
$title.Font = New-Object System.Drawing.Font(
    "Segoe UI", 24, [System.Drawing.FontStyle]::Bold
)
$title.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($title)

$subtitle = New-Object System.Windows.Forms.Label
$subtitle.Text = "Record and play back your microphone audio."
$subtitle.Location = New-Object System.Drawing.Point(28, 68)
$subtitle.Size = New-Object System.Drawing.Size(700, 25)
$subtitle.ForeColor = [System.Drawing.Color]::Silver
$form.Controls.Add($subtitle)

# ==========================================
# DEVICE SETTINGS
# ==========================================

$deviceButton = New-Button "OPEN WINDOWS SOUND SETTINGS" 28 110 260 38 `
    ([System.Drawing.Color]::FromArgb(71, 85, 105))

$form.Controls.Add($deviceButton)

$deviceButton.Add_Click({
    Start-Process "ms-settings:sound"
})

$deviceInfo = New-Object System.Windows.Forms.Label
$deviceInfo.Text = "Uses your current Windows default input device."
$deviceInfo.Location = New-Object System.Drawing.Point(305, 117)
$deviceInfo.Size = New-Object System.Drawing.Size(450, 25)
$deviceInfo.ForeColor = [System.Drawing.Color]::Silver
$form.Controls.Add($deviceInfo)

# ==========================================
# DURATION SELECTION
# ==========================================

$durationLabel = New-Object System.Windows.Forms.Label
$durationLabel.Text = "Recording duration"
$durationLabel.Location = New-Object System.Drawing.Point(30, 175)
$durationLabel.Size = New-Object System.Drawing.Size(250, 25)
$durationLabel.Font = New-Object System.Drawing.Font(
    "Segoe UI", 12, [System.Drawing.FontStyle]::Bold
)
$form.Controls.Add($durationLabel)

$durationBox = New-Object System.Windows.Forms.ComboBox
$durationBox.Location = New-Object System.Drawing.Point(30, 210)
$durationBox.Size = New-Object System.Drawing.Size(200, 35)
$durationBox.DropDownStyle = "DropDownList"
$durationBox.Items.Add("5 seconds") | Out-Null
$durationBox.Items.Add("10 seconds") | Out-Null
$durationBox.SelectedIndex = 0
$form.Controls.Add($durationBox)

$durationBox.Add_SelectedIndexChanged({
    if ($durationBox.SelectedIndex -eq 0) {
        $script:Duration = 5
    }
    else {
        $script:Duration = 10
    }
})

# ==========================================
# RECORDING PROGRESS
# ==========================================

$script:StatusLabel = New-Object System.Windows.Forms.Label
$script:StatusLabel.Text = "Choose a duration and press Start Recording."
$script:StatusLabel.Location = New-Object System.Drawing.Point(30, 275)
$script:StatusLabel.Size = New-Object System.Drawing.Size(720, 35)
$script:StatusLabel.Font = New-Object System.Drawing.Font(
    "Segoe UI", 13, [System.Drawing.FontStyle]::Bold
)
$script:StatusLabel.ForeColor = [System.Drawing.Color]::DeepSkyBlue
$form.Controls.Add($script:StatusLabel)

$script:ProgressBar = New-Object System.Windows.Forms.ProgressBar
$script:ProgressBar.Location = New-Object System.Drawing.Point(30, 325)
$script:ProgressBar.Size = New-Object System.Drawing.Size(720, 25)
$script:ProgressBar.Minimum = 0
$script:ProgressBar.Maximum = 100
$form.Controls.Add($script:ProgressBar)

$script:Timer = New-Object System.Windows.Forms.Timer
$script:Timer.Interval = 100

$script:Timer.Add_Tick({

    if (-not $script:Recording) {
        return
    }

    $elapsed = $script:Stopwatch.Elapsed.TotalSeconds
    $percent = [math]::Min(100, [math]::Round(
        ($elapsed / $script:Duration) * 100
    ))

    $script:ProgressBar.Value = [int]$percent

    $remaining = [math]::Max(
        0,
        [math]::Ceiling($script:Duration - $elapsed)
    )

    $script:StatusLabel.Text = "Recording... $remaining seconds remaining"

    if ($elapsed -ge $script:Duration) {
        $script:Stopwatch.Stop()
        Stop-Recording
    }
})

# ==========================================
# RECORD BUTTONS
# ==========================================

$script:RecordButton = New-Button "START RECORDING" 30 385 220 55 `
    ([System.Drawing.Color]::FromArgb(37, 99, 235))

$script:StopButton = New-Button "STOP RECORDING" 280 385 220 55 `
    ([System.Drawing.Color]::FromArgb(71, 85, 105))

$script:StopButton.Enabled = $false

$form.Controls.Add($script:RecordButton)
$form.Controls.Add($script:StopButton)

$script:RecordButton.Add_Click({
    Start-Recording
})

$script:StopButton.Add_Click({
    if ($script:Recording) {
        $script:Stopwatch.Stop()
        Stop-Recording
    }
})

# ==========================================
# PLAYBACK
# ==========================================

$script:PlaybackButton = New-Button "PLAY RECORDING" 530 385 220 55 `
    ([System.Drawing.Color]::FromArgb(22, 128, 61))

$script:PlaybackButton.Enabled = $false
$form.Controls.Add($script:PlaybackButton)

$script:PlaybackButton.Add_Click({
    Play-Recording
})

# ==========================================
# RESULTS
# ==========================================

$resultTitle = New-Object System.Windows.Forms.Label
$resultTitle.Text = "Test result"
$resultTitle.Location = New-Object System.Drawing.Point(30, 465)
$resultTitle.Size = New-Object System.Drawing.Size(200, 25)
$resultTitle.Font = New-Object System.Drawing.Font(
    "Segoe UI", 12, [System.Drawing.FontStyle]::Bold
)
$form.Controls.Add($resultTitle)

$script:ResultLabel = New-Object System.Windows.Forms.Label
$script:ResultLabel.Text = "Not tested"
$script:ResultLabel.Location = New-Object System.Drawing.Point(30, 495)
$script:ResultLabel.Size = New-Object System.Drawing.Size(300, 25)
$script:ResultLabel.ForeColor = [System.Drawing.Color]::Silver
$form.Controls.Add($script:ResultLabel)

$script:PassButton = New-Button "PASS" 400 475 150 45 `
    ([System.Drawing.Color]::FromArgb(22, 128, 61))

$script:FailButton = New-Button "FAIL" 570 475 150 45 `
    ([System.Drawing.Color]::FromArgb(185, 28, 28))

$script:PassButton.Enabled = $false
$script:FailButton.Enabled = $false

$form.Controls.Add($script:PassButton)
$form.Controls.Add($script:FailButton)

$script:PassButton.Add_Click({
    Stop-Playback
    $script:Results = "PASS"
    $script:ResultLabel.Text = "PASS"
    $script:ResultLabel.ForeColor = [System.Drawing.Color]::LightGreen
    Write-PCDiagnosticsResult -Name "Microphone" -Status PASS -Details "User confirmed the microphone recording was clear."
})

$script:FailButton.Add_Click({
    Stop-Playback
    $script:Results = "FAIL"
    $script:ResultLabel.Text = "FAIL"
    $script:ResultLabel.ForeColor = [System.Drawing.Color]::Tomato
    Write-PCDiagnosticsResult -Name "Microphone" -Status FAIL -Details "User reported a microphone problem."
})

# ==========================================
# CLEANUP
# ==========================================

$form.Add_FormClosing({

    if ($script:Recording) {
        try {
            $script:Timer.Stop()
            Invoke-MCI "stop mic"
            Invoke-MCI "close mic"
        }
        catch {}
    }

    Stop-Playback

    if (Test-Path $script:RecordingPath) {
        Remove-Item $script:RecordingPath -Force -ErrorAction SilentlyContinue
    }
})

# ==========================================
# START
# ==========================================

[void]$form.ShowDialog()
