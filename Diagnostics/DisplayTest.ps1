
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Main application integration bridge (safe when run standalone).
. (Join-Path $PSScriptRoot 'Integration.ps1')
$script:PCDiagnosticsName = 'Display'

[System.Windows.Forms.Application]::EnableVisualStyles()

# ============================================================
# Display Diagnostics v2.1
# PowerShell 5.1
# ============================================================

$script:Form = New-Object System.Windows.Forms.Form
$script:Form.Text = "Display Diagnostics"
$script:Form.Size = New-Object System.Drawing.Size(850,680)
$script:Form.MinimumSize = New-Object System.Drawing.Size(850,680)
$script:Form.StartPosition = "CenterScreen"
$script:Form.BackColor = [System.Drawing.Color]::FromArgb(22,27,36)
$script:Form.ForeColor = [System.Drawing.Color]::White
$script:Form.Font = New-Object System.Drawing.Font("Segoe UI",10)

$script:Screens = @()
$script:VideoControllers = @()

# ------------------------------------------------------------
# UI HELPERS
# ------------------------------------------------------------

function New-Label {
    param(
        $Text,
        $X,
        $Y,
        $W = 700,
        $H = 30,
        $Size = 10,
        $Color = "White"
    )

    $label = New-Object System.Windows.Forms.Label
    $label.Text = $Text
    $label.Location = New-Object System.Drawing.Point($X,$Y)
    $label.Size = New-Object System.Drawing.Size($W,$H)
    $label.ForeColor = [System.Drawing.Color]::FromName($Color)
    $label.Font = New-Object System.Drawing.Font("Segoe UI",$Size)
    $label.AutoSize = $false

    return $label
}

function New-Button {
    param(
        $Text,
        $X,
        $Y,
        $W,
        $H,
        $Action
    )

    $button = New-Object System.Windows.Forms.Button
    $button.Text = $Text
    $button.Location = New-Object System.Drawing.Point($X,$Y)
    $button.Size = New-Object System.Drawing.Size($W,$H)
    $button.FlatStyle = "Flat"
    $button.FlatAppearance.BorderSize = 0
    $button.BackColor = [System.Drawing.Color]::FromArgb(48,105,170)
    $button.ForeColor = [System.Drawing.Color]::White
    $button.Font = New-Object System.Drawing.Font("Segoe UI",10)
    $button.Cursor = [System.Windows.Forms.Cursors]::Hand
    $button.Add_Click($Action)

    return $button
}

# ------------------------------------------------------------
# DISPLAY INFORMATION
# ------------------------------------------------------------

function Get-DisplayInformation {

    $script:Screens = @()
    $script:VideoControllers = @()

    try {
        $script:Screens = @(
            [System.Windows.Forms.Screen]::AllScreens
        )
    }
    catch {}

    try {
        $script:VideoControllers = @(
            Get-CimInstance Win32_VideoController -ErrorAction Stop
        )
    }
    catch {}
}

# ------------------------------------------------------------
# HOME PAGE
# ------------------------------------------------------------

function Show-Home {

    $script:Form.Controls.Clear()

    $script:Form.Controls.Add(
        (New-Label "Display Diagnostics" 30 25 750 45 24)
    )

    $script:Form.Controls.Add(
        (New-Label "Check your monitors, graphics hardware and screen." 32 75 750 30 11 "Silver")
    )

    $script:Form.Controls.Add(
        (New-Button "Quick Check" 55 145 220 65 {
            Run-Quick
        })
    )

    $script:Form.Controls.Add(
        (New-Button "Guided Check" 310 145 220 65 {
            Run-Guided
        })
    )

    $script:Form.Controls.Add(
        (New-Button "Advanced Diagnostics" 565 145 220 65 {
            Run-Advanced
        })
    )

    $script:Form.Controls.Add(
        (New-Label "Interactive Display Tests" 55 265 700 35 15)
    )

    $script:Form.Controls.Add(
        (New-Label "Inspect your monitor using full-screen colours." 55 305 730 30 10 "Silver")
    )

    $script:Form.Controls.Add(
        (New-Button "Start Display Colour Test" 55 365 300 60 {
            Start-ColorTest
        })
    )

    $script:Form.Controls.Add(
        (New-Label "Black, White, Red, Green, Blue, Gray and Gradient." 55 455 730 30 10 "Silver")
    )

    $script:Form.Controls.Add(
        (New-Label "Right Arrow / Space: Next     Left Arrow: Previous     Escape: Exit" 55 490 750 35 10 "Silver")
    )

    $script:Form.Controls.Add(
        (New-Label "You can also click the screen to move to the next colour." 55 530 730 30 10 "Silver")
    )

    $script:Form.Controls.Add(
        (New-Label "This visual test helps you inspect the screen. It cannot automatically identify defective pixels." 55 575 750 45 9 "LightGreen")
    )
}

# ------------------------------------------------------------
# REPORT DISPLAY
# ------------------------------------------------------------

function Show-Report {

    param(
        $Title,
        $Lines
    )

    $script:Form.Controls.Clear()

    $script:Form.Controls.Add(
        (New-Label $Title 30 20 750 40 22)
    )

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
        elseif ($line -match "WARNING|FAIL|Attention") {
            $color = "Orange"
        }
        elseif ($line -match "Not Available") {
            $color = "Silver"
        }

        $label = New-Label $line 15 $y 720 42 10 $color

        $panel.Controls.Add($label)

        $y += 43
    }

    $script:Form.Controls.Add($panel)

    $script:Form.Controls.Add(
        (New-Button "Back" 30 585 130 40 {
            Show-Home
        })
    )

    $script:Form.Controls.Add(
        (New-Button "Refresh" 175 585 130 40 {
            Get-DisplayInformation
            Run-Quick
        })
    )
}

# ------------------------------------------------------------
# QUICK CHECK
# ------------------------------------------------------------

function Run-Quick {

    Get-DisplayInformation

    $lines = @()

    $lines += "DISPLAY CHECK RESULT"
    $lines += ""

    if ($script:Screens.Count -gt 0) {
        $lines += "PASS: $($script:Screens.Count) display(s) detected"
    }
    else {
        $lines += "WARNING: No displays detected"
    }

    foreach ($screen in $script:Screens) {

        $bounds = $screen.Bounds

        $lines += ""
        $lines += "Display: $($screen.DeviceName)"
        $lines += "Resolution: $($bounds.Width) x $($bounds.Height)"

        if ($screen.Primary) {
            $lines += "PASS: Primary display"
        }
        else {
            $lines += "Secondary display"
        }
    }

    if ($script:VideoControllers.Count -gt 0) {
        $lines += ""
        $lines += "PASS: Graphics hardware detected"
    }
    else {
        $lines += ""
        $lines += "Not Available: Graphics hardware information"
    }

    $finalStatus = if ($script:Screens.Count -gt 0) { "PASS" } else { "FAIL" }
    Write-PCDiagnosticsResult -Name "Display" -Status $finalStatus -Details "$($script:Screens.Count) display(s) detected; graphics controllers: $($script:VideoControllers.Count)."
    Show-Report "Quick Display Check" $lines
}

# ------------------------------------------------------------
# GUIDED CHECK
# ------------------------------------------------------------

function Run-Guided {

    Get-DisplayInformation

    $lines = @()

    $lines += "STEP 1 OF 3 - MONITOR DETECTION"
    $lines += ""

    if ($script:Screens.Count -gt 0) {
        $lines += "PASS: Found $($script:Screens.Count) display(s)"
    }
    else {
        $lines += "WARNING: No displays detected"
    }

    $lines += ""
    $lines += "STEP 2 OF 3 - DISPLAY RESOLUTION"

    foreach ($screen in $script:Screens) {

        $bounds = $screen.Bounds

        $lines += "PASS: $($screen.DeviceName)"
        $lines += "Resolution: $($bounds.Width) x $($bounds.Height)"
    }

    $lines += ""
    $lines += "STEP 3 OF 3 - GRAPHICS HARDWARE"

    if ($script:VideoControllers.Count -gt 0) {

        foreach ($controller in $script:VideoControllers) {
            $lines += "PASS: $($controller.Name)"
        }

    }
    else {
        $lines += "Not Available: Graphics hardware information"
    }

    $lines += ""
    $lines += "Next: Run the full-screen colour test to inspect your monitor."

    $finalStatus = if ($script:Screens.Count -gt 0) { "PASS" } else { "FAIL" }
    Write-PCDiagnosticsResult -Name "Display" -Status $finalStatus -Details "Guided check found $($script:Screens.Count) display(s)."
    Show-Report "Guided Display Check" $lines
}

# ------------------------------------------------------------
# ADVANCED DIAGNOSTICS
# ------------------------------------------------------------

function Run-Advanced {

    Get-DisplayInformation

    $lines = @()

    $lines += "ADVANCED DISPLAY REPORT"
    $lines += "Generated: $(Get-Date)"
    $lines += "Computer: $env:COMPUTERNAME"
    $lines += ""

    $lines += "CONNECTED DISPLAYS"

    foreach ($screen in $script:Screens) {

        $bounds = $screen.Bounds
        $working = $screen.WorkingArea

        $lines += "----------------------------------------"
        $lines += "Device: $($screen.DeviceName)"
        $lines += "Resolution: $($bounds.Width) x $($bounds.Height)"
        $lines += "Position: $($bounds.X), $($bounds.Y)"
        $lines += "Working area: $($working.Width) x $($working.Height)"
        $lines += "Primary: $($screen.Primary)"
        $lines += "Bits per pixel: $($screen.BitsPerPixel)"
    }

    if ($script:Screens.Count -eq 0) {
        $lines += "No displays detected."
    }

    $lines += ""
    $lines += "GRAPHICS HARDWARE"

    foreach ($controller in $script:VideoControllers) {

        $lines += "----------------------------------------"
        $lines += "Name: $($controller.Name)"
        $lines += "Manufacturer: $($controller.AdapterCompatibility)"
        $lines += "Driver version: $($controller.DriverVersion)"
        $lines += "Video processor: $($controller.VideoProcessor)"
        $lines += "Current resolution: $($controller.CurrentHorizontalResolution) x $($controller.CurrentVerticalResolution)"
        $lines += "Refresh rate reported by Windows: $($controller.CurrentRefreshRate) Hz"
        $lines += "Video mode: $($controller.VideoModeDescription)"
        $lines += "Driver date: $($controller.DriverDate)"
    }

    if ($script:VideoControllers.Count -eq 0) {
        $lines += "Graphics information unavailable."
    }

    $lines += ""
    $lines += "NOTES"
    $lines += "Monitor information comes from Windows display enumeration."
    $lines += "Refresh rate is reported by the graphics driver."
    $lines += "Some graphics drivers may not provide complete information."
    $lines += "The colour test is a visual inspection, not an automatic pixel test."

    Show-Report "Advanced Display Diagnostics" $lines
}

# ------------------------------------------------------------
# FULL-SCREEN COLOUR TEST - MULTI-MONITOR
# ------------------------------------------------------------

function Start-ColorTest {

    Get-DisplayInformation

    if ($script:Screens.Count -eq 0) {
        [System.Windows.Forms.MessageBox]::Show(
            "Windows could not detect any displays.",
            "Display Colour Test",
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Warning
        ) | Out-Null
        return
    }

    # Every monitor gets its own fullscreen window.
    # All windows share the same colour index and navigation actions.

    $colorSequence = @(
        @{
            Name = "BLACK"
            Color = [System.Drawing.Color]::Black
            Foreground = [System.Drawing.Color]::White
            Gradient = $false
        },
        @{
            Name = "WHITE"
            Color = [System.Drawing.Color]::White
            Foreground = [System.Drawing.Color]::Black
            Gradient = $false
        },
        @{
            Name = "RED"
            Color = [System.Drawing.Color]::Red
            Foreground = [System.Drawing.Color]::White
            Gradient = $false
        },
        @{
            Name = "GREEN"
            Color = [System.Drawing.Color]::Lime
            Foreground = [System.Drawing.Color]::Black
            Gradient = $false
        },
        @{
            Name = "BLUE"
            Color = [System.Drawing.Color]::Blue
            Foreground = [System.Drawing.Color]::White
            Gradient = $false
        },
        @{
            Name = "GRAY"
            Color = [System.Drawing.Color]::Gray
            Foreground = [System.Drawing.Color]::White
            Gradient = $false
        },
        @{
            Name = "GRADIENT"
            Color = [System.Drawing.Color]::Black
            Foreground = [System.Drawing.Color]::White
            Gradient = $true
        }
    )

    $state = @{
        Index = 0
        Closing = $false
        Windows = New-Object System.Collections.ArrayList
    }

    # --------------------------------------------------------
    # UPDATE ALL MONITORS
    # --------------------------------------------------------

    $setColor = {

        $slide = $colorSequence[$state.Index]

        foreach ($item in $state.Windows) {

            $item.Surface.Invalidate()

            if (-not $slide.Gradient) {
                $item.Surface.BackColor = $slide.Color
            }
            else {
                $item.Surface.BackColor = [System.Drawing.Color]::Black
            }

            $item.ColorName.Text = $slide.Name
            $item.ColorName.ForeColor = $slide.Foreground
            $item.Instructions.ForeColor = $slide.Foreground
        }

    }.GetNewClosure()

    # --------------------------------------------------------
    # NEXT COLOUR
    # --------------------------------------------------------

    $nextColor = {

        if ($state.Closing) {
            return
        }

        $state.Index = ($state.Index + 1) % $colorSequence.Count

        & $setColor

    }.GetNewClosure()

    # --------------------------------------------------------
    # PREVIOUS COLOUR
    # --------------------------------------------------------

    $previousColor = {

        if ($state.Closing) {
            return
        }

        $state.Index = (
            $state.Index - 1 + $colorSequence.Count
        ) % $colorSequence.Count

        & $setColor

    }.GetNewClosure()

    # --------------------------------------------------------
    # CLOSE ALL WINDOWS
    # --------------------------------------------------------

    $closeAll = {

        if ($state.Closing) {
            return
        }

        $state.Closing = $true

        foreach ($item in @($state.Windows)) {

            if (-not $item.Window.IsDisposed) {
                $item.Window.Close()
            }
        }

    }.GetNewClosure()

    # --------------------------------------------------------
    # CREATE ONE WINDOW PER MONITOR
    # --------------------------------------------------------

    foreach ($screen in $script:Screens) {

        $colorWindow = New-Object System.Windows.Forms.Form

        $colorWindow.Text = "Display Colour Test"
        $colorWindow.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
        $colorWindow.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
        $colorWindow.Bounds = $screen.Bounds
        $colorWindow.TopMost = $true
        $colorWindow.ShowInTaskbar = $true
        $colorWindow.KeyPreview = $true
        $colorWindow.BackColor = [System.Drawing.Color]::Black

        # Main colour surface
        $surface = New-Object System.Windows.Forms.Panel
        $surface.Dock = [System.Windows.Forms.DockStyle]::Fill
        $surface.BackColor = [System.Drawing.Color]::Black

        # Current colour name
        $colorName = New-Object System.Windows.Forms.Label
        $colorName.Text = "BLACK"
        $colorName.Dock = [System.Windows.Forms.DockStyle]::Bottom
        $colorName.Height = 65
        $colorName.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
        $colorName.Font = New-Object System.Drawing.Font(
            "Segoe UI",18,[System.Drawing.FontStyle]::Bold
        )
        $colorName.ForeColor = [System.Drawing.Color]::White
        $colorName.BackColor = [System.Drawing.Color]::Transparent

        # Instructions
        $instructions = New-Object System.Windows.Forms.Label
        $instructions.Text = "SPACE / RIGHT: NEXT     LEFT: PREVIOUS     ESC: EXIT"
        $instructions.Dock = [System.Windows.Forms.DockStyle]::Bottom
        $instructions.Height = 45
        $instructions.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
        $instructions.Font = New-Object System.Drawing.Font("Segoe UI",11)
        $instructions.ForeColor = [System.Drawing.Color]::White
        $instructions.BackColor = [System.Drawing.Color]::Transparent

        $surface.Controls.Add($instructions)
        $surface.Controls.Add($colorName)

        $colorWindow.Controls.Add($surface)

        # Store this monitor's controls
        $windowItem = @{
            Window = $colorWindow
            Surface = $surface
            ColorName = $colorName
            Instructions = $instructions
            ScreenName = $screen.DeviceName
        }

        [void]$state.Windows.Add($windowItem)

        # ----------------------------------------------------
        # GRADIENT DRAWING
        # ----------------------------------------------------

        $surface.Add_Paint({

            param($sender,$eventArgs)

            if ($state.Index -eq 6) {

                $rectangle = $sender.ClientRectangle

                if ($rectangle.Width -gt 0 -and $rectangle.Height -gt 0) {

                    $brush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
                        $rectangle,
                        [System.Drawing.Color]::Black,
                        [System.Drawing.Color]::White,
                        [System.Drawing.Drawing2D.LinearGradientMode]::Horizontal
                    )

                    try {
                        $eventArgs.Graphics.FillRectangle($brush,$rectangle)
                    }
                    finally {
                        $brush.Dispose()
                    }
                }
            }

        }.GetNewClosure())

        # ----------------------------------------------------
        # KEYBOARD CONTROLS
        # ----------------------------------------------------

        $colorWindow.Add_KeyDown({

            param($sender,$eventArgs)

            switch ($eventArgs.KeyCode) {

                ([System.Windows.Forms.Keys]::Escape) {
                    & $closeAll
                    $eventArgs.Handled = $true
                }

                ([System.Windows.Forms.Keys]::Space) {
                    & $nextColor
                    $eventArgs.Handled = $true
                }

                ([System.Windows.Forms.Keys]::Right) {
                    & $nextColor
                    $eventArgs.Handled = $true
                }

                ([System.Windows.Forms.Keys]::Left) {
                    & $previousColor
                    $eventArgs.Handled = $true
                }
            }

        }.GetNewClosure())

        # ----------------------------------------------------
        # MOUSE CLICK CONTROLS
        # ----------------------------------------------------

        # Clicking anywhere on a monitor advances every monitor.

        $mouseNext = {

            & $nextColor

        }.GetNewClosure()

        $colorWindow.Add_MouseClick($mouseNext)
        $surface.Add_MouseClick($mouseNext)
        $colorName.Add_Click($mouseNext)
        $instructions.Add_Click($mouseNext)

        # Closing any individual window closes all of them.
        $colorWindow.Add_FormClosing({

            param($sender,$eventArgs)

            if (-not $state.Closing) {
                & $closeAll
            }

        }.GetNewClosure())
    }

    # --------------------------------------------------------
    # SHOW ALL MONITORS
    # --------------------------------------------------------

    foreach ($item in $state.Windows) {
        $item.Window.Show()
    }

    & $setColor

    # --------------------------------------------------------
    # FOCUS PRIMARY MONITOR
    # --------------------------------------------------------

    $primaryWindow = $null

    foreach ($item in $state.Windows) {

        $matchingScreen = $script:Screens | Where-Object {
            $_.DeviceName -eq $item.ScreenName -and $_.Primary
        } | Select-Object -First 1

        if ($matchingScreen) {
            $primaryWindow = $item.Window
            break
        }
    }

    if ($null -eq $primaryWindow -and $state.Windows.Count -gt 0) {
        $primaryWindow = $state.Windows[0].Window
    }

    if ($null -ne $primaryWindow) {
        $primaryWindow.Activate()
        $primaryWindow.Focus() | Out-Null
    }

    # --------------------------------------------------------
    # KEEP WINDOWS RESPONSIVE
    # --------------------------------------------------------

    while (-not $state.Closing) {

        $anyOpen = $false

        foreach ($item in $state.Windows) {

            if (-not $item.Window.IsDisposed -and $item.Window.Visible) {
                $anyOpen = $true
                break
            }
        }

        if (-not $anyOpen) {
            & $closeAll
            break
        }

        [System.Windows.Forms.Application]::DoEvents()
        Start-Sleep -Milliseconds 10
    }

    # --------------------------------------------------------
    # CLEAN UP
    # --------------------------------------------------------

    foreach ($item in @($state.Windows)) {

        if (-not $item.Window.IsDisposed) {
            $item.Window.Dispose()
        }
    }
}

# ------------------------------------------------------------
# INITIALIZE APPLICATION
# ------------------------------------------------------------

Get-DisplayInformation
Show-Home

[void]$script:Form.ShowDialog()
