
# PC Diagnostics - Camera Test
# Version 1.0
# Requires AForge.NET DLLs in Diagnostics\Assets

$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Main application integration bridge (safe when run standalone).
. (Join-Path $PSScriptRoot 'Integration.ps1')
$script:PCDiagnosticsName = 'Camera'

$assets = Join-Path $PSScriptRoot "Assets"

$dlls = @(
    (Join-Path $assets "AForge.dll"),
    (Join-Path $assets "AForge.Video.dll"),
    (Join-Path $assets "AForge.Video.DirectShow.dll")
)

foreach ($dll in $dlls) {
    if (-not (Test-Path $dll)) {
        [System.Windows.Forms.MessageBox]::Show(
            "Missing DLL:`n$dll",
            "Camera Test - Missing File",
            "OK",
            "Error"
        ) | Out-Null
        exit
    }
}

# Load AForge libraries
try {
    foreach ($dll in $dlls) {
        [System.Reflection.Assembly]::LoadFrom($dll) | Out-Null
    }
}
catch {
    [System.Windows.Forms.MessageBox]::Show(
        "Could not load the AForge libraries.`n`n$($_.Exception.Message)",
        "Camera Test - DLL Error",
        "OK",
        "Error"
    ) | Out-Null
    exit
}

# C# camera helper
$cameraSource = @'
using System;
using System.Drawing;
using System.Windows.Forms;
using AForge.Video;
using AForge.Video.DirectShow;

namespace PCDiagnosticsCamera
{
    public class CameraPreviewController
    {
        private VideoCaptureDevice device;
        private PictureBox preview;

        public string[] GetDeviceNames()
        {
            FilterInfoCollection devices =
                new FilterInfoCollection(FilterCategory.VideoInputDevice);

            string[] names = new string[devices.Count];

            for (int i = 0; i < devices.Count; i++)
                names[i] = devices[i].Name;

            return names;
        }

        public string[] GetDeviceMonikers()
        {
            FilterInfoCollection devices =
                new FilterInfoCollection(FilterCategory.VideoInputDevice);

            string[] monikers = new string[devices.Count];

            for (int i = 0; i < devices.Count; i++)
                monikers[i] = devices[i].MonikerString;

            return monikers;
        }

        public void Start(string moniker, PictureBox pictureBox)
        {
            Stop();

            preview = pictureBox;
            device = new VideoCaptureDevice(moniker);
            device.NewFrame += OnNewFrame;
            device.Start();
        }

        private void OnNewFrame(object sender, NewFrameEventArgs eventArgs)
        {
            Bitmap frame = null;

            try
            {
                frame = (Bitmap)eventArgs.Frame.Clone();

                PictureBox target = preview;

                if (target == null || target.IsDisposed)
                {
                    frame.Dispose();
                    return;
                }

                if (target.InvokeRequired)
                {
                    Bitmap capturedFrame = frame;

                    target.BeginInvoke((MethodInvoker)delegate
                    {
                        if (target.IsDisposed)
                        {
                            capturedFrame.Dispose();
                            return;
                        }

                        Image oldImage = target.Image;
                        target.Image = capturedFrame;

                        if (oldImage != null)
                            oldImage.Dispose();
                    });
                }
                else
                {
                    Image oldImage = target.Image;
                    target.Image = frame;

                    if (oldImage != null)
                        oldImage.Dispose();
                }
            }
            catch
            {
                if (frame != null)
                    frame.Dispose();
            }
        }

        public void Stop()
        {
            if (device != null)
            {
                try
                {
                    device.NewFrame -= OnNewFrame;

                    if (device.IsRunning)
                    {
                        device.SignalToStop();
                        device.WaitForStop();
                    }
                }
                catch { }

                device = null;
            }

            preview = null;
        }
    }
}
'@

try {
    Add-Type -TypeDefinition $cameraSource `
        -Language CSharp `
        -ReferencedAssemblies @(
            "System.dll",
            "System.Drawing.dll",
            "System.Windows.Forms.dll",
            $dlls[0],
            $dlls[1],
            $dlls[2]
        )
}
catch {
    [System.Windows.Forms.MessageBox]::Show(
        "Could not compile the camera helper.`n`n$($_.Exception.Message)",
        "Camera Test - Compilation Error",
        "OK",
        "Error"
    ) | Out-Null
    exit
}

# Camera controller
$controller = New-Object PCDiagnosticsCamera.CameraPreviewController

# Main window
$form = New-Object System.Windows.Forms.Form
$form.Text = "PC Diagnostics - Camera Test"
$form.Size = New-Object System.Drawing.Size(850, 650)
$form.StartPosition = "CenterScreen"
$form.MinimumSize = New-Object System.Drawing.Size(700, 500)
$form.BackColor = [System.Drawing.Color]::FromArgb(25, 32, 45)
$form.ForeColor = [System.Drawing.Color]::White
$form.Font = New-Object System.Drawing.Font("Segoe UI", 10)

# Header
$header = New-Object System.Windows.Forms.Label
$header.Text = "Camera Diagnostics"
$header.Location = New-Object System.Drawing.Point(20, 15)
$header.Size = New-Object System.Drawing.Size(500, 35)
$header.Font = New-Object System.Drawing.Font("Segoe UI", 18, [System.Drawing.FontStyle]::Bold)
$header.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($header)

# Camera selector label
$cameraLabel = New-Object System.Windows.Forms.Label
$cameraLabel.Text = "Select camera:"
$cameraLabel.Location = New-Object System.Drawing.Point(22, 65)
$cameraLabel.Size = New-Object System.Drawing.Size(110, 25)
$form.Controls.Add($cameraLabel)

# Camera selector
$cameraCombo = New-Object System.Windows.Forms.ComboBox
$cameraCombo.Location = New-Object System.Drawing.Point(135, 62)
$cameraCombo.Size = New-Object System.Drawing.Size(420, 30)
$cameraCombo.DropDownStyle = "DropDownList"
$cameraCombo.BackColor = [System.Drawing.Color]::FromArgb(42, 52, 70)
$cameraCombo.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($cameraCombo)

# Refresh button
$refreshButton = New-Object System.Windows.Forms.Button
$refreshButton.Text = "Refresh"
$refreshButton.Location = New-Object System.Drawing.Point(570, 60)
$refreshButton.Size = New-Object System.Drawing.Size(100, 32)
$refreshButton.FlatStyle = "Flat"
$refreshButton.BackColor = [System.Drawing.Color]::FromArgb(55, 75, 105)
$refreshButton.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($refreshButton)

# Preview area
$preview = New-Object System.Windows.Forms.PictureBox
$preview.Location = New-Object System.Drawing.Point(22, 110)
$preview.Size = New-Object System.Drawing.Size(790, 390)
$preview.BorderStyle = "FixedSingle"
$preview.BackColor = [System.Drawing.Color]::FromArgb(12, 16, 24)
$preview.SizeMode = "Zoom"
$form.Controls.Add($preview)

# Preview placeholder
$placeholder = New-Object System.Windows.Forms.Label
$placeholder.Text = "Camera preview will appear here"
$placeholder.Dock = "Fill"
$placeholder.TextAlign = "MiddleCenter"
$placeholder.ForeColor = [System.Drawing.Color]::Silver
$placeholder.BackColor = [System.Drawing.Color]::FromArgb(12, 16, 24)
$preview.Controls.Add($placeholder)

# Status
$status = New-Object System.Windows.Forms.Label
$status.Text = "Status: Waiting for camera"
$status.Location = New-Object System.Drawing.Point(22, 515)
$status.Size = New-Object System.Drawing.Size(500, 25)
$status.ForeColor = [System.Drawing.Color]::LightSkyBlue
$form.Controls.Add($status)

# Start button
$startButton = New-Object System.Windows.Forms.Button
$startButton.Text = "Start Preview"
$startButton.Location = New-Object System.Drawing.Point(22, 550)
$startButton.Size = New-Object System.Drawing.Size(130, 38)
$startButton.FlatStyle = "Flat"
$startButton.BackColor = [System.Drawing.Color]::FromArgb(35, 125, 85)
$startButton.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($startButton)

# Stop button
$stopButton = New-Object System.Windows.Forms.Button
$stopButton.Text = "Stop Preview"
$stopButton.Location = New-Object System.Drawing.Point(162, 550)
$stopButton.Size = New-Object System.Drawing.Size(130, 38)
$stopButton.FlatStyle = "Flat"
$stopButton.BackColor = [System.Drawing.Color]::FromArgb(150, 65, 65)
$stopButton.ForeColor = [System.Drawing.Color]::White
$stopButton.Enabled = $false
$form.Controls.Add($stopButton)

# Pass button
$passButton = New-Object System.Windows.Forms.Button
$passButton.Text = "PASS"
$passButton.Location = New-Object System.Drawing.Point(530, 550)
$passButton.Size = New-Object System.Drawing.Size(120, 38)
$passButton.FlatStyle = "Flat"
$passButton.BackColor = [System.Drawing.Color]::FromArgb(35, 125, 85)
$passButton.ForeColor = [System.Drawing.Color]::White
$passButton.Enabled = $false
$form.Controls.Add($passButton)

# Fail button
$failButton = New-Object System.Windows.Forms.Button
$failButton.Text = "FAIL"
$failButton.Location = New-Object System.Drawing.Point(660, 550)
$failButton.Size = New-Object System.Drawing.Size(120, 38)
$failButton.FlatStyle = "Flat"
$failButton.BackColor = [System.Drawing.Color]::FromArgb(150, 65, 65)
$failButton.ForeColor = [System.Drawing.Color]::White
$failButton.Enabled = $false
$form.Controls.Add($failButton)

# Camera arrays
$script:cameraMonikers = @()

# Refresh cameras
$refreshCameras = {
    try {
        $controller.Stop()

        $cameraCombo.Items.Clear()
        $script:cameraMonikers = @()

        $names = $controller.GetDeviceNames()
        $monikers = $controller.GetDeviceMonikers()

        for ($i = 0; $i -lt $names.Length; $i++) {
            [void]$cameraCombo.Items.Add($names[$i])
            $script:cameraMonikers += $monikers[$i]
        }

        if ($cameraCombo.Items.Count -gt 0) {
            $cameraCombo.SelectedIndex = 0
            $status.Text = "Status: $($cameraCombo.Items.Count) camera(s) detected"
            $status.ForeColor = [System.Drawing.Color]::LightSkyBlue
        }
        else {
            $status.Text = "Status: No cameras detected"
            $status.ForeColor = [System.Drawing.Color]::Orange
        }
    }
    catch {
        $status.Text = "Status: Camera detection failed"
        [System.Windows.Forms.MessageBox]::Show(
            $_.Exception.Message,
            "Camera Detection Error",
            "OK",
            "Error"
        ) | Out-Null
    }
}

# Refresh button
$refreshButton.Add_Click($refreshCameras)

# Start preview
$startButton.Add_Click({
    if ($cameraCombo.SelectedIndex -lt 0) {
        [System.Windows.Forms.MessageBox]::Show(
            "Please select a camera first.",
            "Camera Test"
        ) | Out-Null
        return
    }

    try {
        $selectedMoniker = $script:cameraMonikers[$cameraCombo.SelectedIndex]

        $placeholder.Visible = $false
        $controller.Start($selectedMoniker, $preview)

        $status.Text = "Status: Starting camera..."
        $status.ForeColor = [System.Drawing.Color]::LightSkyBlue

        $startButton.Enabled = $false
        $stopButton.Enabled = $true
        $cameraCombo.Enabled = $false
        $refreshButton.Enabled = $false
        $passButton.Enabled = $true
        $failButton.Enabled = $true
    }
    catch {
        $status.Text = "Status: Could not start camera"
        $status.ForeColor = [System.Drawing.Color]::OrangeRed

        [System.Windows.Forms.MessageBox]::Show(
            $_.Exception.Message,
            "Camera Start Error",
            "OK",
            "Error"
        ) | Out-Null

        $placeholder.Visible = $true
    }
})

# Stop preview
$stopPreview = {
    $controller.Stop()

    if ($preview.Image) {
        $oldImage = $preview.Image
        $preview.Image = $null
        $oldImage.Dispose()
    }

    $placeholder.Visible = $true

    $startButton.Enabled = $true
    $stopButton.Enabled = $false
    $cameraCombo.Enabled = $true
    $refreshButton.Enabled = $true

    $status.Text = "Status: Preview stopped"
    $status.ForeColor = [System.Drawing.Color]::LightSkyBlue
}

$stopButton.Add_Click($stopPreview)

# Pass / Fail
$passButton.Add_Click({
    $status.Text = "Result: PASS - Camera working"
    $status.ForeColor = [System.Drawing.Color]::LightGreen
    Write-PCDiagnosticsResult -Name "Camera" -Status PASS -Details "User confirmed camera preview is working."
})

$failButton.Add_Click({
    $status.Text = "Result: FAIL - Camera issue reported"
    $status.ForeColor = [System.Drawing.Color]::OrangeRed
    Write-PCDiagnosticsResult -Name "Camera" -Status FAIL -Details "User reported a camera issue."
})

# Closing cleanup
$form.Add_FormClosing({
    $controller.Stop()

    if ($preview.Image) {
        $oldImage = $preview.Image
        $preview.Image = $null
        $oldImage.Dispose()
    }
})

# Initial camera scan
& $refreshCameras

# Show window
[void]$form.ShowDialog()
