
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

[System.Windows.Forms.Application]::EnableVisualStyles()

# ==========================================
# PC DIAGNOSTICS - MP3 SPEAKER TEST
# ==========================================

# Main application integration bridge (safe when run standalone).
. (Join-Path $PSScriptRoot 'Integration.ps1')
$script:PCDiagnosticsName = 'Speakers'

$script:AudioPath = Join-Path $PSScriptRoot "Assets\SpeakerTest.mp3"
$script:MediaPlayer = $null
$script:CurrentTest = $null

$script:Results = @{
    Left  = "Not tested"
    Right = "Not tested"
    Both  = "Not tested"
}

# Check that the MP3 exists
if (-not (Test-Path $script:AudioPath)) {
    [System.Windows.Forms.MessageBox]::Show(
        "SpeakerTest.mp3 was not found.`n`nExpected location:`n$script:AudioPath",
        "Missing Audio File",
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Error
    )
    exit
}

# ==========================================
# AUDIO FUNCTIONS
# ==========================================

function Stop-TestSound {
    if ($script:MediaPlayer) {
        try {
            $script:MediaPlayer.Stop()
            $script:MediaPlayer.Close()
        }
        catch {}

        $script:MediaPlayer = $null
    }
}

function Start-SpeakerTest {
    param([string]$Channel)

    Stop-TestSound

    $script:CurrentTest = $Channel

    try {
        $script:MediaPlayer = New-Object System.Windows.Media.MediaPlayer

        # Set stereo balance:
        # -1 = Left only
        #  0 = Both channels
        #  1 = Right only

        switch ($Channel) {
            "Left"  { $script:MediaPlayer.Balance = -1 }
            "Right" { $script:MediaPlayer.Balance = 1 }
            "Both"  { $script:MediaPlayer.Balance = 0 }
        }

        $script:MediaPlayer.Volume = 0.5

        $script:MediaPlayer.Add_MediaOpened({
            if ($script:MediaPlayer) {
                $script:MediaPlayer.Play()
                $script:StatusLabel.Text = "Playing $($script:CurrentTest) speaker test..."
                $script:StatusLabel.ForeColor = [System.Drawing.Color]::DeepSkyBlue
            }
        })

        $script:MediaPlayer.Add_MediaEnded({
            $script:StatusLabel.Text = "$($script:CurrentTest) playback finished. Did you hear it?"
            $script:StatusLabel.ForeColor = [System.Drawing.Color]::White
        })

        $script:MediaPlayer.Add_MediaFailed({
            param($sender, $eventArgs)

            $message = "Could not play the MP3 file."

            if ($eventArgs.ErrorException) {
                $message = $eventArgs.ErrorException.Message
            }

            $script:StatusLabel.Text = "Playback error: $message"
            $script:StatusLabel.ForeColor = [System.Drawing.Color]::Tomato
        })

        $script:StatusLabel.Text = "Loading $Channel test..."
        $script:StatusLabel.ForeColor = [System.Drawing.Color]::DeepSkyBlue

        $script:HeardButton.Enabled = $true
        $script:NotHeardButton.Enabled = $true

        $script:MediaPlayer.Open([System.Uri]::new($script:AudioPath))
    }
    catch {
        $script:StatusLabel.Text = "Playback error: $($_.Exception.Message)"
        $script:StatusLabel.ForeColor = [System.Drawing.Color]::Tomato

        Stop-TestSound
    }
}

function Update-Results {
    $script:ResultsLabel.Text = (
        "LEFT: $($script:Results.Left)     |     " +
        "RIGHT: $($script:Results.Right)     |     " +
        "BOTH: $($script:Results.Both)"
    )
}

function Save-Result {
    param([string]$Result)

    if (-not $script:CurrentTest) {
        return
    }

    $test = $script:CurrentTest

    Stop-TestSound

    $script:Results[$test] = $Result

    $script:StatusLabel.Text = "$test test: $Result"
    $script:StatusLabel.ForeColor = [System.Drawing.Color]::White

    $script:HeardButton.Enabled = $false
    $script:NotHeardButton.Enabled = $false

    Update-Results

    $tested = @($script:Results.Values | Where-Object { $_ -ne "Not tested" })
    if ($tested.Count -eq 3) {
        $failed = @($tested | Where-Object { $_ -ne "PASS" }).Count
        $finalStatus = if ($failed -eq 0) { "PASS" } else { "FAIL" }
        Write-PCDiagnosticsResult -Name "Speakers" -Status $finalStatus -Details "Left: $($script:Results.Left); Right: $($script:Results.Right); Both: $($script:Results.Both)."
    }
}

# ==========================================
# WINDOW
# ==========================================

$form = New-Object System.Windows.Forms.Form

$form.Text = "PC Diagnostics - Speaker Test"
$form.Size = New-Object System.Drawing.Size(850, 570)
$form.MinimumSize = New-Object System.Drawing.Size(750, 500)
$form.StartPosition = "CenterScreen"
$form.BackColor = [System.Drawing.Color]::FromArgb(15, 23, 42)
$form.ForeColor = [System.Drawing.Color]::White
$form.Font = New-Object System.Drawing.Font("Segoe UI", 10)

# ==========================================
# TITLE
# ==========================================

$title = New-Object System.Windows.Forms.Label
$title.Text = "Speaker Diagnostics"
$title.Location = New-Object System.Drawing.Point(25, 20)
$title.Size = New-Object System.Drawing.Size(700, 45)
$title.Font = New-Object System.Drawing.Font(
    "Segoe UI", 24, [System.Drawing.FontStyle]::Bold
)
$title.ForeColor = [System.Drawing.Color]::White

$form.Controls.Add($title)

$subtitle = New-Object System.Windows.Forms.Label
$subtitle.Text = "Test your computer's left and right audio output."
$subtitle.Location = New-Object System.Drawing.Point(28, 68)
$subtitle.Size = New-Object System.Drawing.Size(700, 25)
$subtitle.ForeColor = [System.Drawing.Color]::Silver

$form.Controls.Add($subtitle)

# ==========================================
# INSTRUCTIONS
# ==========================================

$instructions = New-Object System.Windows.Forms.Label
$instructions.Text = "Make sure your speakers or headphones are connected and Windows volume is at a comfortable level."
$instructions.Location = New-Object System.Drawing.Point(28, 115)
$instructions.Size = New-Object System.Drawing.Size(770, 45)
$instructions.BackColor = [System.Drawing.Color]::FromArgb(30, 41, 59)
$instructions.ForeColor = [System.Drawing.Color]::White
$instructions.Padding = New-Object System.Windows.Forms.Padding(10)

$form.Controls.Add($instructions)

# ==========================================
# BUTTON CREATOR
# ==========================================

function New-TestButton {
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
    $button.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $button.FlatAppearance.BorderSize = 0

    $button.Font = New-Object System.Drawing.Font(
        "Segoe UI", 12, [System.Drawing.FontStyle]::Bold
    )

    return $button
}

# ==========================================
# SPEAKER BUTTONS
# ==========================================

$leftButton = New-TestButton "TEST LEFT" 45 205 220 110 `
    ([System.Drawing.Color]::FromArgb(37, 99, 235))

$bothButton = New-TestButton "TEST BOTH" 305 205 220 110 `
    ([System.Drawing.Color]::FromArgb(37, 99, 235))

$rightButton = New-TestButton "TEST RIGHT" 565 205 220 110 `
    ([System.Drawing.Color]::FromArgb(37, 99, 235))

$form.Controls.Add($leftButton)
$form.Controls.Add($bothButton)
$form.Controls.Add($rightButton)

$leftButton.Add_Click({
    Start-SpeakerTest -Channel "Left"
})

$bothButton.Add_Click({
    Start-SpeakerTest -Channel "Both"
})

$rightButton.Add_Click({
    Start-SpeakerTest -Channel "Right"
})

# ==========================================
# STATUS
# ==========================================

$script:StatusLabel = New-Object System.Windows.Forms.Label

$script:StatusLabel.Text = "Choose a test to begin."
$script:StatusLabel.Location = New-Object System.Drawing.Point(30, 335)
$script:StatusLabel.Size = New-Object System.Drawing.Size(760, 35)
$script:StatusLabel.Font = New-Object System.Drawing.Font(
    "Segoe UI", 14, [System.Drawing.FontStyle]::Bold
)
$script:StatusLabel.ForeColor = [System.Drawing.Color]::DeepSkyBlue

$form.Controls.Add($script:StatusLabel)

# ==========================================
# RESULT BUTTONS
# ==========================================

$script:HeardButton = New-TestButton "I HEARD IT" 175 385 190 45 `
    ([System.Drawing.Color]::FromArgb(22, 128, 61))

$script:NotHeardButton = New-TestButton "DIDN'T HEAR IT" 385 385 190 45 `
    ([System.Drawing.Color]::FromArgb(185, 28, 28))

$script:HeardButton.Enabled = $false
$script:NotHeardButton.Enabled = $false

$form.Controls.Add($script:HeardButton)
$form.Controls.Add($script:NotHeardButton)

$script:HeardButton.Add_Click({
    Save-Result -Result "PASS"
})

$script:NotHeardButton.Add_Click({
    Save-Result -Result "NOT HEARD"
})

# ==========================================
# RESULTS DISPLAY
# ==========================================

$script:ResultsLabel = New-Object System.Windows.Forms.Label

$script:ResultsLabel.Location = New-Object System.Drawing.Point(30, 455)
$script:ResultsLabel.Size = New-Object System.Drawing.Size(770, 30)
$script:ResultsLabel.ForeColor = [System.Drawing.Color]::LightGray
$script:ResultsLabel.Font = New-Object System.Drawing.Font("Segoe UI", 10)

$form.Controls.Add($script:ResultsLabel)

Update-Results

# ==========================================
# STOP BUTTON
# ==========================================

$stopButton = New-TestButton "STOP SOUND" 330 495 160 35 `
    ([System.Drawing.Color]::FromArgb(71, 85, 105))

$stopButton.Font = New-Object System.Drawing.Font("Segoe UI", 9)

$form.Controls.Add($stopButton)

$stopButton.Add_Click({
    Stop-TestSound

    $script:StatusLabel.Text = "Playback stopped."
    $script:HeardButton.Enabled = $false
    $script:NotHeardButton.Enabled = $false
})

# ==========================================
# CLEANUP
# ==========================================

$form.Add_FormClosing({
    Stop-TestSound
})

# ==========================================
# START
# ==========================================

[void]$form.ShowDialog()
