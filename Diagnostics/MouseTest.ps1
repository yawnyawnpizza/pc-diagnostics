
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

# Main application integration bridge (safe when run standalone).
. (Join-Path $PSScriptRoot 'Integration.ps1')
$script:PCDiagnosticsName = 'Mouse'

# Shared test state
$script:LeftClicks = 0
$script:RightClicks = 0
$script:MiddleClicks = 0
$script:ScrollCount = 0
$script:MovementCount = 0
$script:Distance = 0.0
$script:LastPoint = $null
$script:LastDot = $null
$script:TrailCount = 0

# Theme brushes
$script:NormalBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#334155")
$script:ActiveBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#16A34A")
$script:TrailBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#38BDF8")
$script:DotBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#86EFAC")

# Window
$script:Window = New-Object System.Windows.Window
$script:Window.Title = "PC Diagnostics - Mouse Test"
$script:Window.Width = 1050
$script:Window.Height = 850
$script:Window.MinWidth = 850
$script:Window.MinHeight = 700
$script:Window.WindowStartupLocation = "CenterScreen"
$script:Window.Background = "#111827"
$script:Window.Foreground = "White"

# Main layout
$script:Root = New-Object System.Windows.Controls.StackPanel
$script:Root.Margin = "25"
$script:Window.Content = $script:Root

# Header
$title = New-Object System.Windows.Controls.TextBlock
$title.Text = "Mouse Diagnostics"
$title.FontSize = 28
$title.FontWeight = "Bold"
$title.Foreground = "White"
$title.Margin = "0,0,0,5"
$script:Root.Children.Add($title) | Out-Null

$description = New-Object System.Windows.Controls.TextBlock
$description.Text = "Test your mouse buttons, movement, and scroll wheel."
$description.Foreground = "#AAB7C8"
$description.FontSize = 14
$description.Margin = "0,0,0,12"
$script:Root.Children.Add($description) | Out-Null

# Status
$script:Status = New-Object System.Windows.Controls.TextBlock
$script:Status.Text = "Move your mouse into the tracking area to begin."
$script:Status.Foreground = "#86EFAC"
$script:Status.FontSize = 15
$script:Status.Margin = "0,0,0,12"
$script:Root.Children.Add($script:Status) | Out-Null

# Mouse graphic
$mouseArea = New-Object System.Windows.Controls.StackPanel
$mouseArea.HorizontalAlignment = "Center"
$mouseArea.Margin = "0,0,0,12"
$script:Root.Children.Add($mouseArea) | Out-Null

$mouseBody = New-Object System.Windows.Controls.Border
$mouseBody.Width = 105
$mouseBody.Height = 145
$mouseBody.CornerRadius = "48,48,25,25"
$mouseBody.Background = "#263449"
$mouseBody.BorderBrush = "#64748B"
$mouseBody.BorderThickness = "2"
$mouseArea.Children.Add($mouseBody) | Out-Null

$mouseGrid = New-Object System.Windows.Controls.Grid
$mouseGrid.ColumnDefinitions.Add((New-Object System.Windows.Controls.ColumnDefinition))
$mouseGrid.ColumnDefinitions.Add((New-Object System.Windows.Controls.ColumnDefinition))
$mouseBody.Child = $mouseGrid

$script:LeftVisual = New-Object System.Windows.Controls.Border
$script:LeftVisual.Background = "#334155"
$script:LeftVisual.BorderBrush = "#64748B"
$script:LeftVisual.BorderThickness = "0,0,1,1"
$script:LeftVisual.CornerRadius = "45,0,0,0"
$script:LeftVisual.Margin = "2"
[System.Windows.Controls.Grid]::SetColumn($script:LeftVisual, 0)
$mouseGrid.Children.Add($script:LeftVisual) | Out-Null

$script:RightVisual = New-Object System.Windows.Controls.Border
$script:RightVisual.Background = "#334155"
$script:RightVisual.BorderBrush = "#64748B"
$script:RightVisual.BorderThickness = "1,0,0,1"
$script:RightVisual.CornerRadius = "0,45,0,0"
$script:RightVisual.Margin = "2"
[System.Windows.Controls.Grid]::SetColumn($script:RightVisual, 1)
$mouseGrid.Children.Add($script:RightVisual) | Out-Null

$script:WheelVisual = New-Object System.Windows.Controls.Border
$script:WheelVisual.Width = 12
$script:WheelVisual.Height = 30
$script:WheelVisual.Background = "#94A3B8"
$script:WheelVisual.CornerRadius = "6"
$script:WheelVisual.HorizontalAlignment = "Center"
$script:WheelVisual.VerticalAlignment = "Top"
$script:WheelVisual.Margin = "0,7,0,0"
[System.Windows.Controls.Grid]::SetColumnSpan($script:WheelVisual, 2)
$mouseGrid.Children.Add($script:WheelVisual) | Out-Null

# Tracking heading
$trackingTitle = New-Object System.Windows.Controls.TextBlock
$trackingTitle.Text = "Live Mouse Tracking"
$trackingTitle.FontSize = 18
$trackingTitle.FontWeight = "Bold"
$trackingTitle.Foreground = "White"
$trackingTitle.Margin = "0,0,0,5"
$script:Root.Children.Add($trackingTitle) | Out-Null

$trackingDescription = New-Object System.Windows.Controls.TextBlock
$trackingDescription.Text = "Move your mouse around inside this panel. Your path will appear below."
$trackingDescription.FontSize = 12
$trackingDescription.Foreground = "#AAB7C8"
$trackingDescription.Margin = "0,0,0,8"
$script:Root.Children.Add($trackingDescription) | Out-Null

# Tracking canvas
$canvasBorder = New-Object System.Windows.Controls.Border
$canvasBorder.BorderBrush = "#40516A"
$canvasBorder.BorderThickness = "1"
$canvasBorder.CornerRadius = "5"
$canvasBorder.Background = "#0B1220"
$script:Root.Children.Add($canvasBorder) | Out-Null

$script:Canvas = New-Object System.Windows.Controls.Canvas
$script:Canvas.Height = 220
$script:Canvas.Background = "#0B1220"
$script:Canvas.ClipToBounds = $true
$script:Canvas.Focusable = $true
$script:Canvas.Cursor = [System.Windows.Input.Cursors]::Cross
$canvasBorder.Child = $script:Canvas

# Coordinates
$script:Coordinates = New-Object System.Windows.Controls.TextBlock
$script:Coordinates.Text = "X: --     Y: --"
$script:Coordinates.FontSize = 14
$script:Coordinates.Foreground = "#86EFAC"
$script:Coordinates.Margin = "0,9,0,12"
$script:Root.Children.Add($script:Coordinates) | Out-Null

# Counter panel
$counterGrid = New-Object System.Windows.Controls.Grid
$counterGrid.Margin = "0,0,0,15"
$script:Root.Children.Add($counterGrid) | Out-Null

$labels = @(
    "Left clicks",
    "Right clicks",
    "Middle clicks",
    "Scroll steps",
    "Move events",
    "Distance (units)"
)

$script:CounterValues = @()

for ($i = 0; $i -lt 6; $i++) {
    $column = New-Object System.Windows.Controls.ColumnDefinition
    $column.Width = "*"
    $counterGrid.ColumnDefinitions.Add($column)

    $card = New-Object System.Windows.Controls.StackPanel
    $card.HorizontalAlignment = "Center"

    $number = New-Object System.Windows.Controls.TextBlock
    $number.Text = "0"
    $number.FontSize = 21
    $number.FontWeight = "Bold"
    $number.Foreground = "#86EFAC"
    $number.HorizontalAlignment = "Center"

    $label = New-Object System.Windows.Controls.TextBlock
    $label.Text = $labels[$i]
    $label.FontSize = 11
    $label.Foreground = "#AAB7C8"
    $label.HorizontalAlignment = "Center"

    $card.Children.Add($number) | Out-Null
    $card.Children.Add($label) | Out-Null

    [System.Windows.Controls.Grid]::SetColumn($card, $i)
    $counterGrid.Children.Add($card) | Out-Null

    $script:CounterValues += $number
}

# Buttons
$buttonPanel = New-Object System.Windows.Controls.StackPanel
$buttonPanel.Orientation = "Horizontal"
$buttonPanel.HorizontalAlignment = "Center"
$script:Root.Children.Add($buttonPanel) | Out-Null

$script:ResetButton = New-Object System.Windows.Controls.Button
$script:ResetButton.Content = "Reset Test"
$script:ResetButton.Width = 130
$script:ResetButton.Height = 38
$script:ResetButton.Background = "#334155"
$script:ResetButton.Foreground = "White"
$script:ResetButton.BorderBrush = "#64748B"
$script:ResetButton.Cursor = "Hand"
$buttonPanel.Children.Add($script:ResetButton) | Out-Null

$script:PassButton = New-Object System.Windows.Controls.Button
$script:PassButton.Content = "Mark PASS"
$script:PassButton.Width = 105
$script:PassButton.Height = 38
$script:PassButton.Margin = "10,0,0,0"
$script:PassButton.Background = "#166534"
$script:PassButton.Foreground = "White"
$script:PassButton.Cursor = "Hand"
$script:PassButton.Add_Click({
    Write-PCDiagnosticsResult -Name "Mouse" -Status PASS -Details "Movement: $script:MovementCount; left clicks: $script:LeftClicks; right clicks: $script:RightClicks; middle clicks: $script:MiddleClicks; scroll steps: $script:ScrollCount. User marked PASS."
    $script:Status.Text = "Result saved: PASS"
})
$script:FailButton = New-Object System.Windows.Controls.Button
$script:FailButton.Content = "Mark FAIL"
$script:FailButton.Width = 105
$script:FailButton.Height = 38
$script:FailButton.Margin = "8,0,0,0"
$script:FailButton.Background = "#991B1B"
$script:FailButton.Foreground = "White"
$script:FailButton.Cursor = "Hand"
$script:FailButton.Add_Click({
    Write-PCDiagnosticsResult -Name "Mouse" -Status FAIL -Details "Movement: $script:MovementCount; left clicks: $script:LeftClicks; right clicks: $script:RightClicks; middle clicks: $script:MiddleClicks; scroll steps: $script:ScrollCount. User marked FAIL."
    $script:Status.Text = "Result saved: FAIL"
})
$buttonPanel.Children.Add($script:PassButton) | Out-Null
$buttonPanel.Children.Add($script:FailButton) | Out-Null

# Update counters
function Update-Counters {
    $script:CounterValues[0].Text = "$script:LeftClicks"
    $script:CounterValues[1].Text = "$script:RightClicks"
    $script:CounterValues[2].Text = "$script:MiddleClicks"
    $script:CounterValues[3].Text = "$script:ScrollCount"
    $script:CounterValues[4].Text = "$script:MovementCount"
    $script:CounterValues[5].Text = [math]::Round($script:Distance, 1)
}

# Draw movement
function Draw-Movement {
    param(
        [double]$X,
        [double]$Y
    )

    $newPoint = [System.Windows.Point]::new($X, $Y)

    if ($null -ne $script:LastPoint) {
        $dx = $X - $script:LastPoint.X
        $dy = $Y - $script:LastPoint.Y

        $script:Distance += [math]::Sqrt(($dx * $dx) + ($dy * $dy))

        $line = New-Object System.Windows.Shapes.Line
        $line.X1 = $script:LastPoint.X
        $line.Y1 = $script:LastPoint.Y
        $line.X2 = $X
        $line.Y2 = $Y
        $line.Stroke = $script:TrailBrush
        $line.StrokeThickness = 2
        $line.IsHitTestVisible = $false

        [void]$script:Canvas.Children.Add($line)
    }

    $script:LastPoint = $newPoint
    $script:MovementCount++
    $script:TrailCount++

    # Create the cursor marker once, then move it
    if ($null -eq $script:LastDot) {
        $script:LastDot = New-Object System.Windows.Shapes.Ellipse
        $script:LastDot.Width = 10
        $script:LastDot.Height = 10
        $script:LastDot.Fill = $script:DotBrush
        $script:LastDot.IsHitTestVisible = $false
        [void]$script:Canvas.Children.Add($script:LastDot)
    }

    [System.Windows.Controls.Canvas]::SetLeft($script:LastDot, $X - 5)
    [System.Windows.Controls.Canvas]::SetTop($script:LastDot, $Y - 5)

    # Prevent unlimited drawing
    if ($script:TrailCount -gt 1200) {
        $script:Canvas.Children.Clear()
        $script:LastDot = $null
        $script:LastPoint = $null
        $script:TrailCount = 0
    }
}

# Movement event
$script:Canvas.Add_MouseMove({
    param($sender, $e)

    $point = $e.GetPosition($script:Canvas)

    $x = [math]::Round($point.X, 1)
    $y = [math]::Round($point.Y, 1)

    $script:Coordinates.Text = "X: $x     Y: $y"

    Draw-Movement -X $point.X -Y $point.Y

    $script:Status.Text = "Mouse movement detected."
    Update-Counters
})

$script:Canvas.Add_MouseEnter({
    $script:Status.Text = "Tracking active. Move your mouse."
    $script:Canvas.Focus() | Out-Null
})

$script:Canvas.Add_MouseLeave({
    $script:Status.Text = "Cursor left the tracking area."
})

# Left button
$script:Canvas.Add_PreviewMouseLeftButtonDown({
    $script:LeftClicks++
    $script:LeftVisual.Background = $script:ActiveBrush
    $script:Status.Text = "Left mouse button detected."
    Update-Counters
})

$script:Canvas.Add_PreviewMouseLeftButtonUp({
    $script:LeftVisual.Background = $script:NormalBrush
})

# Right button
$script:Canvas.Add_PreviewMouseRightButtonDown({
    $script:RightClicks++
    $script:RightVisual.Background = $script:ActiveBrush
    $script:Status.Text = "Right mouse button detected."
    Update-Counters
})

$script:Canvas.Add_PreviewMouseRightButtonUp({
    $script:RightVisual.Background = $script:NormalBrush
})

# Middle button
$script:Canvas.Add_PreviewMouseDown({
    param($sender, $e)

    if ($e.ChangedButton -eq [System.Windows.Input.MouseButton]::Middle) {
        $script:MiddleClicks++
        $script:WheelVisual.Background = $script:ActiveBrush
        $script:Status.Text = "Middle mouse button detected."
        Update-Counters
    }
})

$script:Canvas.Add_PreviewMouseUp({
    param($sender, $e)

    if ($e.ChangedButton -eq [System.Windows.Input.MouseButton]::Middle) {
        $script:WheelVisual.Background = "#94A3B8"
    }
})

# Scroll wheel
$script:Canvas.Add_PreviewMouseWheel({
    param($sender, $e)

    $steps = [math]::Max(1, [math]::Abs([math]::Truncate($e.Delta / 120)))
    $script:ScrollCount += $steps

    if ($e.Delta -gt 0) {
        $script:Status.Text = "Scroll wheel detected: Up."
    }
    else {
        $script:Status.Text = "Scroll wheel detected: Down."
    }

    Update-Counters
})

# Reset
$script:ResetButton.Add_Click({

    $script:LeftClicks = 0
    $script:RightClicks = 0
    $script:MiddleClicks = 0
    $script:ScrollCount = 0
    $script:MovementCount = 0
    $script:Distance = 0
    $script:LastPoint = $null
    $script:LastDot = $null
    $script:TrailCount = 0

    $script:Canvas.Children.Clear()
    $script:Coordinates.Text = "X: --     Y: --"

    $script:LeftVisual.Background = $script:NormalBrush
    $script:RightVisual.Background = $script:NormalBrush
    $script:WheelVisual.Background = "#94A3B8"

    $script:Status.Text = "Test reset. Move your mouse into the tracking area."
    Update-Counters
})

Update-Counters

[void]$script:Window.ShowDialog()
