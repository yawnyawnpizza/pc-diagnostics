
# ============================================================
# PC DIAGNOSTICS
# Version 0.3.1
# Milestone 3 - Diagnostic Integration & Test History
# PowerShell 5.1 + WPF
# ============================================================

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms

# ------------------------------------------------------------
# PATHS AND APPLICATION DATA
# ------------------------------------------------------------

$script:AppRoot = $PSScriptRoot
$script:DiagnosticsFolder = Join-Path $script:AppRoot "Diagnostics"
$script:HistoryFile = Join-Path $script:AppRoot "TestHistory.json"

$script:ActiveDiagnostic = $null
$script:TestHistory = @()

# ------------------------------------------------------------
# DIAGNOSTIC DEFINITIONS
# ------------------------------------------------------------

$script:Categories = @(
    @{Name="Display"; Description="Monitor and screen testing"; File="DisplayTest.ps1"}
    @{Name="Keyboard"; Description="Key and input testing"; File="KeyboardTest.ps1"}
    @{Name="Mouse"; Description="Movement and button testing"; File="MouseTest.ps1"}
    @{Name="Speakers"; Description="Audio output testing"; File="SpeakerTest.ps1"}
    @{Name="Microphone"; Description="Audio input testing"; File="MicrophoneTest.ps1"}
    @{Name="Camera"; Description="Camera functionality"; File="CameraTest.ps1"}
    @{Name="Internet"; Description="Network connectivity"; File="InternetTest.ps1"}
    @{Name="Bluetooth"; Description="Bluetooth connectivity"; File="BluetoothTest.ps1"}
    @{Name="USB"; Description="USB device detection"; File="USBTest.ps1"}
    @{Name="Battery"; Description="Battery health information"; File="BatteryTest.ps1"}
    @{Name="Storage"; Description="Drive health and capacity"; File="StorageTest.ps1"}
    @{Name="Memory"; Description="RAM information and testing"; File="MemoryTest.ps1"}
)

# ------------------------------------------------------------
# BRUSH HELPER
# ------------------------------------------------------------

function Get-Brush {
    param([string]$Color)
    return [Windows.Media.BrushConverter]::new().ConvertFromString($Color)
}

# ------------------------------------------------------------
# SYSTEM INFORMATION
# ------------------------------------------------------------

function Get-SystemInformation {
    try {
        $os = Get-CimInstance Win32_OperatingSystem
        $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
        $computer = Get-CimInstance Win32_ComputerSystem

        return @{
            Windows = $os.Caption
            Build = $os.BuildNumber
            CPU = $cpu.Name.Trim()
            RAM = [math]::Round($computer.TotalPhysicalMemory / 1GB, 1)
            Manufacturer = $computer.Manufacturer
            Model = $computer.Model
            ComputerName = $env:COMPUTERNAME
        }
    }
    catch {
        return @{
            Windows = "Unknown"
            Build = "Unknown"
            CPU = "Unknown"
            RAM = 0
            Manufacturer = "Unknown"
            Model = "Unknown"
            ComputerName = $env:COMPUTERNAME
        }
    }
}

# ------------------------------------------------------------
# HISTORY STORAGE
# ------------------------------------------------------------

function Load-TestHistory {
    $script:TestHistory = @()

    if (-not (Test-Path -LiteralPath $script:HistoryFile)) {
        return
    }

    try {
        $json = Get-Content -LiteralPath $script:HistoryFile -Raw -ErrorAction Stop

        if (-not [string]::IsNullOrWhiteSpace($json)) {
            $data = ConvertFrom-Json -InputObject $json -ErrorAction Stop
            $script:TestHistory = @($data)
        }
    }
    catch {
        [System.Windows.MessageBox]::Show(
            "The saved test history could not be read. A new history will be started.`n`n$($_.Exception.Message)",
            "History Warning",
            "OK",
            "Warning"
        ) | Out-Null

        $script:TestHistory = @()
    }
}

function Save-TestHistory {
    try {
        $json = ConvertTo-Json -InputObject @($script:TestHistory) -Depth 5
        $temporaryFile = "$($script:HistoryFile).tmp"

        Set-Content -LiteralPath $temporaryFile -Value $json -Encoding UTF8 -ErrorAction Stop

        Move-Item -LiteralPath $temporaryFile `
                  -Destination $script:HistoryFile `
                  -Force `
                  -ErrorAction Stop

        return $true
    }
    catch {
        [System.Windows.MessageBox]::Show(
            "The test history could not be saved.`n`n$($_.Exception.Message)",
            "History Error",
            "OK",
            "Warning"
        ) | Out-Null

        return $false
    }
}

function Add-TestHistoryRecord {
    param(
        [Parameter(Mandatory=$true)]
        $Record
    )

    $script:TestHistory = @($Record) + @($script:TestHistory)

    if ($script:TestHistory.Count -gt 500) {
        $script:TestHistory = @($script:TestHistory | Select-Object -First 500)
    }

    Save-TestHistory | Out-Null
    Update-HistoryDisplay
}

# ------------------------------------------------------------
# HISTORY DISPLAY
# ------------------------------------------------------------

function Get-StatusColor {
    param([string]$Status)

    switch ($Status) {
        "PASS"           { return "#2EAA75" }
        "FAIL"           { return "#E05D5D" }
        "NOT APPLICABLE" { return "#8993A7" }
        default          { return "#D99A3D" }
    }
}

function New-HistoryRow {
    param($Record)

    $border = New-Object Windows.Controls.Border
    $border.Background = Get-Brush "#1B202C"
    $border.CornerRadius = New-Object Windows.CornerRadius 8
    $border.Padding = New-Object Windows.Thickness 13
    $border.Margin = New-Object Windows.Thickness 0,0,0,8

    $grid = New-Object Windows.Controls.Grid

    $widths = @(
        [Windows.GridLength]::new(1.2, [Windows.GridUnitType]::Star)
        [Windows.GridLength]::new(1.2, [Windows.GridUnitType]::Star)
        [Windows.GridLength]::new(1.5, [Windows.GridUnitType]::Star)
        [Windows.GridLength]::new(3, [Windows.GridUnitType]::Star)
    )

    foreach ($width in $widths) {
        $column = New-Object Windows.Controls.ColumnDefinition
        $column.Width = $width
        $grid.ColumnDefinitions.Add($column)
    }

    $name = New-Object Windows.Controls.TextBlock
    $name.Text = [string]$Record.Name
    $name.Foreground = Get-Brush "#F1F3F9"
    $name.FontWeight = "SemiBold"
    $name.VerticalAlignment = "Center"
    $name.Margin = New-Object Windows.Thickness 0,0,8,0
    $name.TextWrapping = "Wrap"

    $statusBorder = New-Object Windows.Controls.Border
    $statusBorder.Background = Get-Brush (Get-StatusColor $Record.Status)
    $statusBorder.CornerRadius = New-Object Windows.CornerRadius 5
    $statusBorder.Padding = New-Object Windows.Thickness 8,5,8,5
    $statusBorder.HorizontalAlignment = "Left"
    $statusBorder.VerticalAlignment = "Center"

    $statusText = New-Object Windows.Controls.TextBlock
    $statusText.Text = [string]$Record.Status
    $statusText.Foreground = [Windows.Media.Brushes]::White
    $statusText.FontSize = 10
    $statusText.FontWeight = "Bold"

    $statusBorder.Child = $statusText

    $date = New-Object Windows.Controls.TextBlock
    $date.Text = [string]$Record.DateTime
    $date.Foreground = Get-Brush "#B8C0D0"
    $date.VerticalAlignment = "Center"
    $date.Margin = New-Object Windows.Thickness 0,0,8,0
    $date.TextWrapping = "Wrap"

    $details = New-Object Windows.Controls.TextBlock
    $details.Text = [string]$Record.Details
    $details.Foreground = Get-Brush "#8993A7"
    $details.VerticalAlignment = "Center"
    $details.TextWrapping = "Wrap"

    [Windows.Controls.Grid]::SetColumn($name, 0)
    [Windows.Controls.Grid]::SetColumn($statusBorder, 1)
    [Windows.Controls.Grid]::SetColumn($date, 2)
    [Windows.Controls.Grid]::SetColumn($details, 3)

    $grid.Children.Add($name) | Out-Null
    $grid.Children.Add($statusBorder) | Out-Null
    $grid.Children.Add($date) | Out-Null
    $grid.Children.Add($details) | Out-Null

    $border.Child = $grid
    return $border
}

function Update-HistoryDisplay {
    if (-not $script:HistoryList) {
        return
    }

    $script:HistoryList.Children.Clear()

    if ($script:TestHistory.Count -eq 0) {
        $empty = New-Object Windows.Controls.TextBlock
        $empty.Text = "No diagnostic history yet.`nRun a diagnostic to see its results here."
        $empty.Foreground = Get-Brush "#8993A7"
        $empty.FontSize = 14
        $empty.TextAlignment = "Center"
        $empty.Margin = New-Object Windows.Thickness 0,40,0,0

        $script:HistoryList.Children.Add($empty) | Out-Null
    }
    else {
        foreach ($record in $script:TestHistory) {
            $row = New-HistoryRow -Record $record
            $script:HistoryList.Children.Add($row) | Out-Null
        }
    }

    $script:HistoryCountText.Text = "$($script:TestHistory.Count) saved diagnostic result(s)."
}

# ------------------------------------------------------------
# PAGE NAVIGATION
# ------------------------------------------------------------

function Hide-AllPages {
    $script:DashboardPage.Visibility = "Collapsed"
    $script:DiagnosticsPage.Visibility = "Collapsed"
    $script:ResultsPage.Visibility = "Collapsed"
}

function Set-ActiveNavigation {
    param([string]$Active)

    $buttons = @{
        Dashboard = $script:DashboardButton
        Diagnostics = $script:DiagnosticsButton
        Results = $script:ResultsButton
    }

    foreach ($key in $buttons.Keys) {
        if ($key -eq $Active) {
            $buttons[$key].Background = Get-Brush "#263957"
            $buttons[$key].Foreground = [Windows.Media.Brushes]::White
        }
        else {
            $buttons[$key].Background = [Windows.Media.Brushes]::Transparent
            $buttons[$key].Foreground = Get-Brush "#B8C0D0"
        }
    }
}

function Show-Dashboard {
    Hide-AllPages
    $script:DashboardPage.Visibility = "Visible"
    $script:PageTitle.Text = "Dashboard"
    $script:PageSubtitle.Text = "Your PC health overview"
    Set-ActiveNavigation "Dashboard"
}

function Show-Diagnostics {
    Hide-AllPages
    $script:DiagnosticsPage.Visibility = "Visible"
    $script:PageTitle.Text = "Diagnostics"
    $script:PageSubtitle.Text = "Select a diagnostic to get started"
    Set-ActiveNavigation "Diagnostics"
}

function Show-Results {
    Hide-AllPages
    $script:ResultsPage.Visibility = "Visible"
    $script:PageTitle.Text = "Test Results"
    $script:PageSubtitle.Text = "Your saved diagnostic history"

    Update-HistoryDisplay
    Set-ActiveNavigation "Results"
}

# ------------------------------------------------------------
# DIAGNOSTIC LAUNCHING
# ------------------------------------------------------------

function Start-Diagnostic {
    param(
        [Parameter(Mandatory=$true)]
        $Category
    )

    if ($script:ActiveDiagnostic) {
        try {
            if (-not $script:ActiveDiagnostic.Process.HasExited) {
                [System.Windows.MessageBox]::Show(
                    "A diagnostic is already running.`n`nPlease finish or close it before starting another.",
                    "Diagnostic Running",
                    "OK",
                    "Information"
                ) | Out-Null

                return
            }
        }
        catch {}
    }

    $scriptPath = Join-Path $script:DiagnosticsFolder $Category.File

    if (-not (Test-Path -LiteralPath $scriptPath)) {
        [System.Windows.MessageBox]::Show(
            "The diagnostic file could not be found:`n`n$scriptPath",
            "Missing Diagnostic",
            "OK",
            "Error"
        ) | Out-Null

        return
    }

    $resultFolder = Join-Path $env:TEMP "PCDiagnostics"

    if (-not (Test-Path -LiteralPath $resultFolder)) {
        New-Item -ItemType Directory -Path $resultFolder -Force | Out-Null
    }

    $resultFile = Join-Path $resultFolder ("Result_" + [guid]::NewGuid().ToString() + ".json")

    try {
        $startInfo = New-Object System.Diagnostics.ProcessStartInfo
        $startInfo.FileName = Join-Path $PSHOME "powershell.exe"

        # Diagnostic windows must remain visible.
        $startInfo.Arguments = '-NoLogo -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Normal -File "' + $scriptPath + '"'

        $startInfo.UseShellExecute = $false
        $startInfo.CreateNoWindow = $false
        $startInfo.WorkingDirectory = $script:DiagnosticsFolder

        # Used by Integration.ps1 to return results to the main app.
        $startInfo.EnvironmentVariables["PCDIAGNOSTICS_RESULT_FILE"] = $resultFile

        $process = New-Object System.Diagnostics.Process
        $process.StartInfo = $startInfo

        $null = $process.Start()

        $script:ActiveDiagnostic = @{
            Process = $process
            ResultFile = $resultFile
            Name = $Category.Name
            Started = Get-Date
        }

        $script:StatusText.Text = "Running $($Category.Name) diagnostic..."
        $script:DiagnosticTimer.Start()
    }
    catch {
        [System.Windows.MessageBox]::Show(
            "Could not start the diagnostic.`n`n$($_.Exception.Message)",
            "Launch Error",
            "OK",
            "Error"
        ) | Out-Null
    }
}

# ------------------------------------------------------------
# COMPLETE DIAGNOSTIC AND RECORD RESULT
# ------------------------------------------------------------

function Complete-ActiveDiagnostic {
    if (-not $script:ActiveDiagnostic) {
        return
    }

    $active = $script:ActiveDiagnostic

    try {
        if (-not $active.Process.HasExited) {
            return
        }
    }
    catch {
        return
    }

    $script:DiagnosticTimer.Stop()
    $record = $null

    try {
        if (Test-Path -LiteralPath $active.ResultFile) {
            $json = Get-Content -LiteralPath $active.ResultFile -Raw -ErrorAction Stop
            $result = ConvertFrom-Json -InputObject $json -ErrorAction Stop

            $validStatuses = @("PASS", "FAIL", "NOT APPLICABLE", "INCOMPLETE")
            $status = [string]$result.Status

            if ($status -notin $validStatuses) {
                $status = "INCOMPLETE"
            }

            $record = [PSCustomObject]@{
                Name = if ($result.Name) { [string]$result.Name } else { $active.Name }
                Status = $status
                Details = [string]$result.Details
                DateTime = if ($result.DateTime) {
                    [string]$result.DateTime
                }
                else {
                    (Get-Date).ToString("yyyy-MM-dd hh:mm:ss tt")
                }
                Computer = if ($result.Computer) {
                    [string]$result.Computer
                }
                else {
                    $env:COMPUTERNAME
                }
            }
        }
        else {
            $record = [PSCustomObject]@{
                Name = $active.Name
                Status = "INCOMPLETE"
                Details = "The diagnostic was closed before a result was submitted."
                DateTime = (Get-Date).ToString("yyyy-MM-dd hh:mm:ss tt")
                Computer = $env:COMPUTERNAME
            }
        }
    }
    catch {
        $record = [PSCustomObject]@{
            Name = $active.Name
            Status = "INCOMPLETE"
            Details = "The diagnostic result could not be read."
            DateTime = (Get-Date).ToString("yyyy-MM-dd hh:mm:ss tt")
            Computer = $env:COMPUTERNAME
        }
    }

    Add-TestHistoryRecord -Record $record
    $script:StatusText.Text = "$($record.Name): $($record.Status)"

    if (Test-Path -LiteralPath $active.ResultFile) {
        Remove-Item -LiteralPath $active.ResultFile -Force -ErrorAction SilentlyContinue
    }

    try {
        $active.Process.Dispose()
    }
    catch {}

    $script:ActiveDiagnostic = $null
}

# ------------------------------------------------------------
# CREATE DIAGNOSTIC CARDS
# ------------------------------------------------------------

function Add-DiagnosticCards {
    param($Target)

    foreach ($category in $script:Categories) {
        $button = New-Object Windows.Controls.Button

        $button.Background = Get-Brush "#1B202C"
        $button.Foreground = [Windows.Media.Brushes]::White
        $button.BorderThickness = New-Object Windows.Thickness 0
        $button.Padding = New-Object Windows.Thickness 13
        $button.Margin = New-Object Windows.Thickness 0,0,10,10
        $button.MinHeight = 100
        $button.Cursor = [Windows.Input.Cursors]::Hand
        $button.HorizontalContentAlignment = "Stretch"

        $stack = New-Object Windows.Controls.StackPanel

        $title = New-Object Windows.Controls.TextBlock
        $title.Text = $category.Name
        $title.FontSize = 15
        $title.FontWeight = "SemiBold"

        $description = New-Object Windows.Controls.TextBlock
        $description.Text = $category.Description
        $description.Foreground = Get-Brush "#8993A7"
        $description.FontSize = 11
        $description.Margin = New-Object Windows.Thickness 0,7,0,0
        $description.TextWrapping = "Wrap"

        $stack.Children.Add($title) | Out-Null
        $stack.Children.Add($description) | Out-Null

        $button.Content = $stack
        $selectedCategory = $category

        $button.Add_Click({
            Start-Diagnostic -Category $selectedCategory
        }.GetNewClosure())

        $Target.Children.Add($button) | Out-Null
    }
}

# ------------------------------------------------------------
# MAIN WINDOW XAML
# ------------------------------------------------------------

[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="PC Diagnostics"
        Height="760"
        Width="1120"
        MinHeight="620"
        MinWidth="900"
        WindowStartupLocation="CenterScreen"
        Background="#10131A"
        Foreground="#F1F3F9"
        FontFamily="Segoe UI">

    <Window.Resources>

        <Style TargetType="Button" x:Key="NavButton">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Foreground" Value="#B8C0D0"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="15,12"/>
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="FontSize" Value="14"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Background="{TemplateBinding Background}"
                                CornerRadius="8"
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter VerticalAlignment="Center"/>
                        </Border>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="Button" x:Key="ActionButton">
            <Setter Property="Background" Value="#3978F6"/>
            <Setter Property="Foreground" Value="White"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="16,10"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="Cursor" Value="Hand"/>
        </Style>

    </Window.Resources>

    <Grid>

        <Grid.ColumnDefinitions>
            <ColumnDefinition Width="225"/>
            <ColumnDefinition Width="*"/>
        </Grid.ColumnDefinitions>

        <!-- SIDEBAR: THREE MENU ITEMS ONLY -->

        <Border Grid.Column="0" Background="#171B25">

            <DockPanel Margin="18">

                <StackPanel>

                    <!-- BRANDING AT TOP -->

                    <StackPanel Orientation="Horizontal" Margin="0,8,0,35">

                        <Border Background="#3978F6"
                                Width="38"
                                Height="38"
                                CornerRadius="10">

                            <TextBlock Text="PC"
                                       Foreground="White"
                                       FontSize="15"
                                       FontWeight="Bold"
                                       HorizontalAlignment="Center"
                                       VerticalAlignment="Center"/>

                        </Border>

                        <StackPanel Margin="11,0,0,0"
                                    VerticalAlignment="Center">

                            <TextBlock Text="PC Diagnostics"
                                       FontSize="16"
                                       FontWeight="SemiBold"/>

                            <TextBlock Text="Hardware health"
                                       Foreground="#8993A7"
                                       FontSize="11"/>

                        </StackPanel>

                    </StackPanel>

                    <!-- DASHBOARD -->

                    <Button x:Name="DashboardButton"
                            Style="{StaticResource NavButton}"
                            Margin="0,2">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE80F;"
                                       FontFamily="Segoe MDL2 Assets"
                                       FontSize="16"
                                       Margin="0,0,10,0"
                                       VerticalAlignment="Center"/>
                            <TextBlock Text="Dashboard"
                                       VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>

                    <!-- DIAGNOSTICS -->

                    <Button x:Name="DiagnosticsButton"
                            Style="{StaticResource NavButton}"
                            Margin="0,2">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE9D9;"
                                       FontFamily="Segoe MDL2 Assets"
                                       FontSize="16"
                                       Margin="0,0,10,0"
                                       VerticalAlignment="Center"/>
                            <TextBlock Text="Diagnostics"
                                       VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>

                    <!-- TEST RESULTS -->

                    <Button x:Name="ResultsButton"
                            Style="{StaticResource NavButton}"
                            Margin="0,2">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE9D2;"
                                       FontFamily="Segoe MDL2 Assets"
                                       FontSize="16"
                                       Margin="0,0,10,0"
                                       VerticalAlignment="Center"/>
                            <TextBlock Text="Test Results"
                                       VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>

                </StackPanel>

            </DockPanel>

        </Border>

        <!-- MAIN CONTENT -->

        <Grid Grid.Column="1" Margin="30">

            <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="*"/>
                <RowDefinition Height="Auto"/>
            </Grid.RowDefinitions>

            <StackPanel Grid.Row="0" Margin="0,0,0,22">

                <TextBlock x:Name="PageTitle"
                           Text="Dashboard"
                           FontSize="27"
                           FontWeight="SemiBold"/>

                <TextBlock x:Name="PageSubtitle"
                           Text="Your PC health overview"
                           Foreground="#8993A7"
                           FontSize="13"
                           Margin="0,5,0,0"/>

            </StackPanel>

            <Grid Grid.Row="1">

                <!-- DASHBOARD -->

                <ScrollViewer x:Name="DashboardPage"
                              VerticalScrollBarVisibility="Auto">

                    <StackPanel>

                        <Border Background="#1B263A"
                                CornerRadius="14"
                                Padding="22"
                                Margin="0,0,0,20">

                            <StackPanel>

                                <TextBlock Text="Welcome to PC Diagnostics"
                                           FontSize="20"
                                           FontWeight="SemiBold"/>

                                <TextBlock Text="Let's make sure everything is working properly."
                                           Foreground="#AAB6CA"
                                           Margin="0,8,0,15"
                                           TextWrapping="Wrap"/>

                                <Button x:Name="RunDiagnosticsButton"
                                        Content="Browse diagnostics  →"
                                        Style="{StaticResource ActionButton}"
                                        HorizontalAlignment="Left"/>

                            </StackPanel>

                        </Border>

                        <TextBlock Text="System overview"
                                   FontSize="18"
                                   FontWeight="SemiBold"
                                   Margin="0,0,0,12"/>

                        <UniformGrid Columns="2" Margin="0,0,0,22">

                            <Border Background="#1B202C"
                                    CornerRadius="10"
                                    Padding="16"
                                    Margin="0,0,8,8">

                                <StackPanel>
                                    <TextBlock Text="PROCESSOR"
                                               Foreground="#8993A7"
                                               FontSize="10"/>

                                    <TextBlock x:Name="CpuText"
                                               Text="Loading..."
                                               FontSize="14"
                                               FontWeight="SemiBold"
                                               Margin="0,9,0,0"
                                               TextWrapping="Wrap"/>
                                </StackPanel>

                            </Border>

                            <Border Background="#1B202C"
                                    CornerRadius="10"
                                    Padding="16"
                                    Margin="8,0,0,8">

                                <StackPanel>
                                    <TextBlock Text="INSTALLED MEMORY"
                                               Foreground="#8993A7"
                                               FontSize="10"/>

                                    <TextBlock x:Name="RamText"
                                               Text="Loading..."
                                               FontSize="20"
                                               FontWeight="SemiBold"
                                               Margin="0,9,0,0"/>
                                </StackPanel>

                            </Border>

                            <Border Background="#1B202C"
                                    CornerRadius="10"
                                    Padding="16"
                                    Margin="0,8,8,0">

                                <StackPanel>
                                    <TextBlock Text="OPERATING SYSTEM"
                                               Foreground="#8993A7"
                                               FontSize="10"/>

                                    <TextBlock x:Name="OsText"
                                               Text="Loading..."
                                               FontSize="14"
                                               FontWeight="SemiBold"
                                               Margin="0,9,0,0"
                                               TextWrapping="Wrap"/>
                                </StackPanel>

                            </Border>

                            <Border Background="#1B202C"
                                    CornerRadius="10"
                                    Padding="16"
                                    Margin="8,8,0,0">

                                <StackPanel>
                                    <TextBlock Text="COMPUTER"
                                               Foreground="#8993A7"
                                               FontSize="10"/>

                                    <TextBlock x:Name="ModelText"
                                               Text="Loading..."
                                               FontSize="14"
                                               FontWeight="SemiBold"
                                               Margin="0,9,0,0"
                                               TextWrapping="Wrap"/>
                                </StackPanel>

                            </Border>

                        </UniformGrid>

                        <TextBlock Text="Quick diagnostics"
                                   FontSize="18"
                                   FontWeight="SemiBold"
                                   Margin="0,0,0,12"/>

                        <UniformGrid x:Name="DashboardCards"
                                     Columns="3"/>

                    </StackPanel>

                </ScrollViewer>

                <!-- DIAGNOSTICS PAGE -->

                <ScrollViewer x:Name="DiagnosticsPage"
                              Visibility="Collapsed"
                              VerticalScrollBarVisibility="Auto">

                    <StackPanel>

                        <Border Background="#1B263A"
                                CornerRadius="12"
                                Padding="17"
                                Margin="0,0,0,18">

                            <StackPanel>
                                <TextBlock Text="Choose a diagnostic"
                                           FontSize="17"
                                           FontWeight="SemiBold"/>

                                <TextBlock Text="Select a category below to open its diagnostic tool."
                                           Foreground="#AAB6CA"
                                           Margin="0,6,0,0"
                                           TextWrapping="Wrap"/>
                            </StackPanel>

                        </Border>

                        <UniformGrid x:Name="DiagnosticsCards"
                                     Columns="3"/>

                    </StackPanel>

                </ScrollViewer>

                <!-- TEST RESULTS PAGE -->

                <Grid x:Name="ResultsPage"
                      Visibility="Collapsed">

                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                    </Grid.RowDefinitions>

                    <DockPanel Grid.Row="0" Margin="0,0,0,15">

                        <Button x:Name="ClearHistoryButton"
                                Content="Clear history"
                                DockPanel.Dock="Right"
                                Padding="12,8"
                                Background="#303747"
                                Foreground="White"
                                BorderThickness="0"/>

                        <TextBlock x:Name="HistoryCountText"
                                   Text="0 saved diagnostic results."
                                   Foreground="#8993A7"
                                   VerticalAlignment="Center"/>

                    </DockPanel>

                    <ScrollViewer Grid.Row="1"
                                  VerticalScrollBarVisibility="Auto">

                        <StackPanel x:Name="HistoryList"/>

                    </ScrollViewer>

                </Grid>

            </Grid>

            <!-- STATUS BAR -->

            <Border Grid.Row="2"
                    Background="#171B25"
                    CornerRadius="7"
                    Padding="10,7"
                    Margin="0,15,0,0">

                <TextBlock x:Name="StatusText"
                           Text="Ready"
                           Foreground="#8993A7"
                           FontSize="11"/>

            </Border>

        </Grid>

    </Grid>

</Window>
"@

# ------------------------------------------------------------
# LOAD WINDOW
# ------------------------------------------------------------

$reader = New-Object System.Xml.XmlNodeReader $xaml
$script:window = [Windows.Markup.XamlReader]::Load($reader)

# ------------------------------------------------------------
# GET CONTROLS
# ------------------------------------------------------------

$script:DashboardButton = $script:window.FindName("DashboardButton")
$script:DiagnosticsButton = $script:window.FindName("DiagnosticsButton")
$script:ResultsButton = $script:window.FindName("ResultsButton")

$script:DashboardPage = $script:window.FindName("DashboardPage")
$script:DiagnosticsPage = $script:window.FindName("DiagnosticsPage")
$script:ResultsPage = $script:window.FindName("ResultsPage")

$script:PageTitle = $script:window.FindName("PageTitle")
$script:PageSubtitle = $script:window.FindName("PageSubtitle")
$script:StatusText = $script:window.FindName("StatusText")

$script:CpuText = $script:window.FindName("CpuText")
$script:RamText = $script:window.FindName("RamText")
$script:OsText = $script:window.FindName("OsText")
$script:ModelText = $script:window.FindName("ModelText")

$script:HistoryList = $script:window.FindName("HistoryList")
$script:HistoryCountText = $script:window.FindName("HistoryCountText")

# ------------------------------------------------------------
# POPULATE SYSTEM INFORMATION
# ------------------------------------------------------------

$system = Get-SystemInformation

$script:CpuText.Text = $system.CPU
$script:RamText.Text = "$($system.RAM) GB"
$script:OsText.Text = "$($system.Windows) (Build $($system.Build))"
$script:ModelText.Text = "$($system.Manufacturer) $($system.Model)"

# ------------------------------------------------------------
# LOAD SAVED HISTORY
# ------------------------------------------------------------

Load-TestHistory

# ------------------------------------------------------------
# CREATE DIAGNOSTIC CARDS
# ------------------------------------------------------------

Add-DiagnosticCards -Target $script:window.FindName("DashboardCards")
Add-DiagnosticCards -Target $script:window.FindName("DiagnosticsCards")

Update-HistoryDisplay

# ------------------------------------------------------------
# DIAGNOSTIC COMPLETION TIMER
# ------------------------------------------------------------

$script:DiagnosticTimer = New-Object Windows.Threading.DispatcherTimer
$script:DiagnosticTimer.Interval = [TimeSpan]::FromMilliseconds(500)

$script:DiagnosticTimer.Add_Tick({
    Complete-ActiveDiagnostic
})

# ------------------------------------------------------------
# BUTTON EVENTS
# ------------------------------------------------------------

$script:DashboardButton.Add_Click({
    Show-Dashboard
})

$script:DiagnosticsButton.Add_Click({
    Show-Diagnostics
})

$script:ResultsButton.Add_Click({
    Show-Results
})

$script:window.FindName("RunDiagnosticsButton").Add_Click({
    Show-Diagnostics
})

$script:window.FindName("ClearHistoryButton").Add_Click({

    if ($script:TestHistory.Count -eq 0) {
        return
    }

    $answer = [System.Windows.MessageBox]::Show(
        "Are you sure you want to permanently clear all saved diagnostic history?",
        "Clear Test History",
        "YesNo",
        "Warning"
    )

    if ($answer -eq "Yes") {
        $script:TestHistory = @()
        Save-TestHistory | Out-Null
        Update-HistoryDisplay
        $script:StatusText.Text = "Test history cleared."
    }
})

# ------------------------------------------------------------
# WINDOW CLOSE HANDLING
# ------------------------------------------------------------

$script:window.Add_Closing({

    if ($script:ActiveDiagnostic) {
        try {
            if (-not $script:ActiveDiagnostic.Process.HasExited) {
                [System.Windows.MessageBox]::Show(
                    "A diagnostic is still running.`n`nPlease finish or close the diagnostic before exiting PC Diagnostics.",
                    "Diagnostic Running",
                    "OK",
                    "Information"
                ) | Out-Null

                $_.Cancel = $true
                return
            }
        }
        catch {}
    }

    $script:DiagnosticTimer.Stop()
})

# ------------------------------------------------------------
# LAUNCH APPLICATION
# ------------------------------------------------------------

Show-Dashboard

$null = $script:window.ShowDialog()
