
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

# Main application integration bridge (safe when run standalone).
. (Join-Path $PSScriptRoot 'Integration.ps1')
$script:PCDiagnosticsName = 'Keyboard'

$script:KeyBorders = @{}
$script:DetectedKeys = @{}
$script:TotalKeys = 0

# Colours
$script:NormalBrush = [System.Windows.Media.SolidColorBrush]::new(
    [System.Windows.Media.ColorConverter]::ConvertFromString("#263449")
)

$script:DetectedBrush = [System.Windows.Media.SolidColorBrush]::new(
    [System.Windows.Media.ColorConverter]::ConvertFromString("#15803D")
)

$script:BorderBrush = [System.Windows.Media.SolidColorBrush]::new(
    [System.Windows.Media.ColorConverter]::ConvertFromString("#40516A")
)

$script:DetectedBorderBrush = [System.Windows.Media.SolidColorBrush]::new(
    [System.Windows.Media.ColorConverter]::ConvertFromString("#4ADE80")
)

# Window
$window = New-Object System.Windows.Window
$window.Title = "PC Diagnostics - Keyboard Diagnostics"
$window.Width = 1350
$window.Height = 850
$window.MinWidth = 1050
$window.MinHeight = 650
$window.WindowStartupLocation = "CenterScreen"
$window.Background = "#111827"
$window.Foreground = "White"

# Main layout
$root = New-Object System.Windows.Controls.DockPanel
$root.LastChildFill = $true
$root.Margin = "24"
$window.Content = $root

# Header
$header = New-Object System.Windows.Controls.StackPanel
[System.Windows.Controls.DockPanel]::SetDock($header, "Top")
$root.Children.Add($header) | Out-Null

$title = New-Object System.Windows.Controls.TextBlock
$title.Text = "Keyboard Diagnostics"
$title.FontSize = 28
$title.FontWeight = "Bold"
$title.Foreground = "White"
$title.Margin = "0,0,0,6"
$header.Children.Add($title) | Out-Null

$description = New-Object System.Windows.Controls.TextBlock
$description.Text = "Press each key on your keyboard to check whether Windows detects it."
$description.FontSize = 14
$description.Foreground = "#AAB7C8"
$description.Margin = "0,0,0,18"
$header.Children.Add($description) | Out-Null

# Status panel
$statusPanel = New-Object System.Windows.Controls.Grid
$statusPanel.Margin = "0,0,0,18"
$statusPanel.ColumnDefinitions.Add((New-Object System.Windows.Controls.ColumnDefinition)) 
$statusPanel.ColumnDefinitions.Add((New-Object System.Windows.Controls.ColumnDefinition))
$statusPanel.ColumnDefinitions.Add((New-Object System.Windows.Controls.ColumnDefinition))

$header.Children.Add($statusPanel) | Out-Null

$statusText = New-Object System.Windows.Controls.TextBlock
$statusText.Text = "Waiting for keyboard input..."
$statusText.FontSize = 16
$statusText.Foreground = "#86EFAC"
$statusText.VerticalAlignment = "Center"
[System.Windows.Controls.Grid]::SetColumn($statusText, 0)
$statusPanel.Children.Add($statusText) | Out-Null

$counterText = New-Object System.Windows.Controls.TextBlock
$counterText.Text = "0 keys detected"
$counterText.FontSize = 16
$counterText.Foreground = "White"
$counterText.HorizontalAlignment = "Center"
$counterText.VerticalAlignment = "Center"
[System.Windows.Controls.Grid]::SetColumn($counterText, 1)
$statusPanel.Children.Add($counterText) | Out-Null

$percentageText = New-Object System.Windows.Controls.TextBlock
$percentageText.Text = "0%"
$percentageText.FontSize = 20
$percentageText.FontWeight = "Bold"
$percentageText.Foreground = "#86EFAC"
$percentageText.HorizontalAlignment = "Right"
$percentageText.VerticalAlignment = "Center"
[System.Windows.Controls.Grid]::SetColumn($percentageText, 2)
$statusPanel.Children.Add($percentageText) | Out-Null

# Scrollable keyboard area
$scroll = New-Object System.Windows.Controls.ScrollViewer
$scroll.VerticalScrollBarVisibility = "Auto"
$scroll.HorizontalScrollBarVisibility = "Auto"
$scroll.Margin = "0,0,0,12"
$root.Children.Add($scroll) | Out-Null

$keyboard = New-Object System.Windows.Controls.StackPanel
$keyboard.HorizontalAlignment = "Center"
$keyboard.Margin = "5"
$scroll.Content = $keyboard

# Keyboard section heading
function Add-SectionTitle {
    param([string]$Text)

    $heading = New-Object System.Windows.Controls.TextBlock
    $heading.Text = $Text
    $heading.FontSize = 15
    $heading.FontWeight = "Bold"
    $heading.Foreground = "#D1D5DB"
    $heading.Margin = "0,16,0,7"
    $keyboard.Children.Add($heading) | Out-Null
}

# Add a row of keys
function Add-KeyRow {
    param(
        [System.Windows.Controls.Panel]$Parent,
        [string[]]$Keys
    )

    $row = New-Object System.Windows.Controls.StackPanel
    $row.Orientation = "Horizontal"
    $row.HorizontalAlignment = "Center"
    $row.Margin = "0,2,0,2"

    foreach ($item in $Keys) {

        $parts = $item.Split("|")

        $label = $parts[0]
        $keyName = $parts[1]
        $width = [double]$parts[2]

        $border = New-Object System.Windows.Controls.Border
        $border.Width = $width
        $border.Height = 48
        $border.Margin = "2"
        $border.Padding = "2"
        $border.CornerRadius = "5"
        $border.Background = $script:NormalBrush
        $border.BorderBrush = $script:BorderBrush
        $border.BorderThickness = "1"
        $border.Tag = $keyName

        $text = New-Object System.Windows.Controls.TextBlock
        $text.Text = $label
        $text.FontSize = 12
        $text.Foreground = "White"
        $text.HorizontalAlignment = "Center"
        $text.VerticalAlignment = "Center"
        $text.TextAlignment = "Center"
        $text.TextWrapping = "Wrap"

        $border.Child = $text

        $row.Children.Add($border) | Out-Null

        # Store the key visual
        $script:KeyBorders[$keyName] = $border
    }

    $Parent.Children.Add($row) | Out-Null
}

# Function row
Add-SectionTitle "Function Keys"

Add-KeyRow $keyboard @(
    "Esc|Escape|55",
    "F1|F1|48",
    "F2|F2|48",
    "F3|F3|48",
    "F4|F4|48",
    "F5|F5|48",
    "F6|F6|48",
    "F7|F7|48",
    "F8|F8|48",
    "F9|F9|48",
    "F10|F10|48",
    "F11|F11|48",
    "F12|F12|48",
    "Print Screen|Snapshot|70",
    "Scroll Lock|Scroll|70",
    "Pause|Pause|65"
)

# Main typing keyboard
Add-SectionTitle "Main Keyboard"

Add-KeyRow $keyboard @(
    "~|OemTilde|48",
    "1|D1|48",
    "2|D2|48",
    "3|D3|48",
    "4|D4|48",
    "5|D5|48",
    "6|D6|48",
    "7|D7|48",
    "8|D8|48",
    "9|D9|48",
    "0|D0|48",
    "-|OemMinus|48",
    "=|OemPlus|48",
    "Backspace|Back|100"
)

Add-KeyRow $keyboard @(
    "Tab|Tab|75",
    "Q|Q|48",
    "W|W|48",
    "E|E|48",
    "R|R|48",
    "T|T|48",
    "Y|Y|48",
    "U|U|48",
    "I|I|48",
    "O|O|48",
    "P|P|48",
    "[|OemOpenBrackets|48",
    "]|OemCloseBrackets|48",
    "\|OemPipe|85"
)

Add-KeyRow $keyboard @(
    "Caps Lock|Capital|90",
    "A|A|48",
    "S|S|48",
    "D|D|48",
    "F|F|48",
    "G|G|48",
    "H|H|48",
    "J|J|48",
    "K|K|48",
    "L|L|48",
    ";|OemSemicolon|48",
    "'|OemQuotes|48",
    "Enter|Return|105"
)

Add-KeyRow $keyboard @(
    "Left Shift|LeftShift|110",
    "Z|Z|48",
    "X|X|48",
    "C|C|48",
    "V|V|48",
    "B|B|48",
    "N|N|48",
    "M|M|48",
    ",|OemComma|48",
    ".|OemPeriod|48",
    "/|OemQuestion|48",
    "Right Shift|RightShift|110"
)

Add-KeyRow $keyboard @(
    "Ctrl|LeftCtrl|65",
    "Win|LWin|55",
    "Alt|LeftAlt|55",
    "Space|Space|300",
    "Alt|RightAlt|55",
    "Win|RWin|55",
    "Menu|Apps|55",
    "Ctrl|RightCtrl|65"
)

# Navigation cluster
Add-SectionTitle "Navigation Keys"

Add-KeyRow $keyboard @(
    "Insert|Insert|75",
    "Home|Home|75",
    "Page Up|Prior|75",
    "Delete|Delete|75",
    "End|End|75",
    "Page Down|Next|75"
)

Add-SectionTitle "Arrow Keys"

Add-KeyRow $keyboard @(
    "Left|Left|75",
    "Down|Down|75",
    "Right|Right|75",
    "Up|Up|75"
)

# Numeric keypad
Add-SectionTitle "Numeric Keypad"

Add-KeyRow $keyboard @(
    "Num Lock|NumLock|65",
    "/|Divide|55",
    "*|Multiply|55",
    "-|Subtract|55"
)

Add-KeyRow $keyboard @(
    "7|NumPad7|55",
    "8|NumPad8|55",
    "9|NumPad9|55",
    "+|Add|55"
)

Add-KeyRow $keyboard @(
    "4|NumPad4|55",
    "5|NumPad5|55",
    "6|NumPad6|55"
)

Add-KeyRow $keyboard @(
    "1|NumPad1|55",
    "2|NumPad2|55",
    "3|NumPad3|55",
    "Enter|Return|55"
)

Add-KeyRow $keyboard @(
    "0|NumPad0|115",
    ".|Decimal|55"
)

# Count unique keys
$script:TotalKeys = $script:KeyBorders.Count

# Footer
$footer = New-Object System.Windows.Controls.StackPanel
$footer.Orientation = "Horizontal"
$footer.HorizontalAlignment = "Center"
$footer.Margin = "0,10,0,0"

[System.Windows.Controls.DockPanel]::SetDock($footer, "Bottom")
$root.Children.Add($footer) | Out-Null

$legend = New-Object System.Windows.Controls.TextBlock
$legend.Text = "BLUE = Not detected     GREEN = Detected"
$legend.Foreground = "#D1D5DB"
$legend.FontSize = 13
$legend.VerticalAlignment = "Center"
$legend.Margin = "0,0,30,0"
$footer.Children.Add($legend) | Out-Null

$resetButton = New-Object System.Windows.Controls.Button
$resetButton.Content = "Reset Test"
$resetButton.Width = 115
$resetButton.Height = 36
$resetButton.Background = "#334155"
$resetButton.Foreground = "White"
$resetButton.BorderBrush = "#64748B"
$resetButton.Cursor = "Hand"
$footer.Children.Add($resetButton) | Out-Null

$passButton = New-Object System.Windows.Controls.Button
$passButton.Content = "Mark PASS"
$passButton.Width = 105
$passButton.Height = 36
$passButton.Margin = "12,0,0,0"
$passButton.Background = "#166534"
$passButton.Foreground = "White"
$passButton.Cursor = "Hand"
$footer.Children.Add($passButton) | Out-Null

$failButton = New-Object System.Windows.Controls.Button
$failButton.Content = "Mark FAIL"
$failButton.Width = 105
$failButton.Height = 36
$failButton.Margin = "8,0,0,0"
$failButton.Background = "#991B1B"
$failButton.Foreground = "White"
$failButton.Cursor = "Hand"
$footer.Children.Add($failButton) | Out-Null

$passButton.Add_Click({
    Write-PCDiagnosticsResult -Name "Keyboard" -Status PASS -Details "$($script:DetectedKeys.Count) of $($script:TotalKeys) keys detected; user marked PASS."
    $statusText.Text = "Result saved: PASS"
})
$failButton.Add_Click({
    Write-PCDiagnosticsResult -Name "Keyboard" -Status FAIL -Details "$($script:DetectedKeys.Count) of $($script:TotalKeys) keys detected; user marked FAIL."
    $statusText.Text = "Result saved: FAIL"
})

# Update counter
function Update-Counter {
    $count = $script:DetectedKeys.Count
    $total = $script:TotalKeys

    if ($total -gt 0) {
        $percentage = [math]::Round(($count / $total) * 100)
    }
    else {
        $percentage = 0
    }

    $counterText.Text = "$count of $total keys detected"
    $percentageText.Text = "$percentage%"
}

# Reset test
$resetButton.Add_Click({

    $script:DetectedKeys.Clear()

    foreach ($keyName in $script:KeyBorders.Keys) {
        $border = $script:KeyBorders[$keyName]
        $border.Background = $script:NormalBrush
        $border.BorderBrush = $script:BorderBrush
    }

    $statusText.Text = "Test reset. Press any key to begin."
    Update-Counter

})

# Detect keyboard input
$window.Add_PreviewKeyDown({

    param($sender, $e)

    $key = $e.Key

    if ($key -eq [System.Windows.Input.Key]::System) {
        $key = $e.SystemKey
    }

    $keyName = $key.ToString()

    if ($script:KeyBorders.ContainsKey($keyName)) {

        if (-not $script:DetectedKeys.ContainsKey($keyName)) {

            $script:DetectedKeys[$keyName] = $true

            $border = $script:KeyBorders[$keyName]
            $border.Background = $script:DetectedBrush
            $border.BorderBrush = $script:DetectedBorderBrush

            Update-Counter
        }

        $statusText.Text = "Detected: $keyName"
    }
    else {
        $statusText.Text = "Received key: $keyName (not displayed)"
    }

})

# Initial counter
Update-Counter

# Show window
[void]$window.ShowDialog()
