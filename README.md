
# PC Diagnostics

A Windows PC diagnostic toolkit built with PowerShell 5.1 and WPF.

PC Diagnostics provides an easy-to-use interface for checking common hardware components and system functionality. It is designed to make PC troubleshooting more accessible to everyday users while also offering advanced diagnostic information for experienced users.

> **Make it your own!**
>
> Feel free to customize PC Diagnostics, modify the interface, add new diagnostic tools, or adapt it to your needs. Have fun experimenting and making it your own!

---

## Features

PC Diagnostics includes 12 diagnostic tools:

| Diagnostic | Description |
|---|---|
| Display | Monitor and screen testing, including multi-monitor colour tests |
| Keyboard | Visual keyboard and key testing |
| Mouse | Mouse movement, buttons and scrolling |
| Speakers | Audio output testing |
| Microphone | Audio recording and playback testing |
| Camera | Live camera preview |
| Internet | Network connectivity diagnostics |
| Bluetooth | Bluetooth hardware and service diagnostics |
| USB | USB device and controller diagnostics |
| Battery | Battery information and health reporting |
| Storage | Drive information and health reporting |
| Memory | RAM information and Windows Memory Diagnostic access |

---

## Requirements

- Windows 10 or Windows 11
- Windows PowerShell 5.1
- .NET Framework components included with Windows
- A working display and input devices

Some diagnostics depend on hardware being present. For example, battery testing may report **Not Applicable** on desktop computers.

Certain advanced Windows diagnostic features may require administrator permissions.

---

## Getting Started

1. Open the [Releases](../../releases) section.
2. Download either the ZIP or RAR archive.
3. Extract the downloaded archive.
4. Open the extracted `PCDiagnostics` folder.
5. Run `Start.bat`.
6. Select a diagnostic from the application.

**ZIP and RAR downloads contain identical files.** Choose whichever archive format you prefer.

---

## Project Structure

The repository contains the uncompressed source code.

```text
PCDiagnostics/
│
├── Start.bat
├── Main.ps1
├── Diagnostics/
│   ├── Integration.ps1
│   ├── KeyboardTest.ps1
│   ├── MouseTest.ps1
│   ├── SpeakerTest.ps1
│   ├── MicrophoneTest.ps1
│   ├── CameraTest.ps1
│   ├── InternetTest.ps1
│   ├── BluetoothTest.ps1
│   ├── USBTest.ps1
│   ├── BatteryTest.ps1
│   ├── StorageTest.ps1
│   ├── MemoryTest.ps1
│   ├── DisplayTest.ps1
│   │
│   └── Assets/
│       ├── SpeakerTest.mp3
│       ├── AForge.dll
│       ├── AForge.Video.dll
│       └── AForge.Video.DirectShow.dll
│
└── TestHistory.json (created automatically)
```

---

## Required Assets

Some diagnostics require additional files to function correctly.

### 1. Speaker Test Audio

The speaker diagnostic requires an MP3 audio file.

**Required filename:** `SpeakerTest.mp3`

**Required location:**

```text
PCDiagnostics/Diagnostics/Assets/SpeakerTest.mp3
```

If you're supplying your own audio file:

1. Find a suitable MP3 audio file.
2. Download it.
3. Rename it to `SpeakerTest.mp3`.
4. Place it inside the `Diagnostics/Assets/` folder.
5. Make sure the filename and extension match exactly.

The audio file is used by the speaker diagnostic to test audio output.

I used a free sound effect from Pixabay, you can download it here:
https://pixabay.com/sound-effects/film-special-effects-positive-response-81640/

If you use your own audio file, make sure you have the appropriate rights to use and redistribute it.

### 2. Camera Diagnostic Libraries

The camera diagnostic uses AForge.NET libraries.

The following files must be located inside `Diagnostics/Assets/`:

- `AForge.dll`
- `AForge.Video.dll`
- `AForge.Video.DirectShow.dll`

AForge.NET website: https://www.aforgenet.com/

These libraries are distributed under their respective licensing terms. See the AForge.NET license for details.

---

## Diagnostic History

PC Diagnostics can save diagnostic results locally in `TestHistory.json`.

Saved information includes:

- Diagnostic name
- Result status
- Date and time
- Additional diagnostic details
- Computer name

The history file is generated automatically when needed and remains on the local computer.

---

## Security

Windows may block downloaded files using a feature called Mark of the Web.

UnblockAll.bat will remove all Mark of the Web in this program's folder.

Some diagnostics may require additional Windows permissions.



## Disclaimer

PC Diagnostics is intended as a troubleshooting and informational tool.

It does not replace professional hardware diagnostics, manufacturer testing tools, or specialized stability testing software.

A diagnostic reporting **PASS** does not guarantee that hardware is completely free of faults.

---

## License

License information for PC Diagnostics will be provided separately.
