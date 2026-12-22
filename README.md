# Rafi Tech Toolkit

A GitHub-hosted Windows 10/11 command-line toolkit. The launcher downloads only the selected tool and verifies its SHA-256 before execution.

## Menu

| Key | Utility | Purpose |
|---|---|---|
| 1 | Hardware Test Bench | Monitor, keyboard, touchscreen and left/right headphone tests. Optional Windows setup preferences. |
| 2 | Laptop Hardware Report | Read-only CPU, RAM, GPU, BIOS, storage, battery and network inventory. |
| 3 | Battery Health Checker | Native Windows Battery Class Driver query for capacity, cycle count when exposed, chemistry, status and voltage. |
| 4 | C: Shrink Calculator | Calculates the MB shrink amount and copies it to the clipboard. Does not modify partitions. |
| 0 | Exit | Exit the toolkit. Enter 0 after a tool to return home. |

## Quick start

PowerShell:

    irm https://raw.githubusercontent.com/alamarrafi-pixel/rafi-tech-toolkit/main/Launch.ps1 | iex

CMD:

    powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/alamarrafi-pixel/rafi-tech-toolkit/main/Launch.ps1 | iex"

## Create your memorable short address (one time)

Run this once in PowerShell:

    irm https://raw.githubusercontent.com/alamarrafi-pixel/rafi-tech-toolkit/main/Create-ShortLink.ps1 | iex

The helper tries the five-character alias `rafi7` first, then checks `rftk7`, `rafi8`, and `rtk77` if needed. It prints the exact address only after the shortener confirms it. Save that printed address; custom aliases are permanent and cannot be edited later.

After creation, your everyday command is:

    irm https://v.gd/YOUR-PRINTED-ALIAS | iex

## Requirements

- Windows 10 or Windows 11.
- Windows PowerShell 5.1 or newer.
- Internet access when starting the launcher and downloading a selected tool.
- 64-bit Windows for the native Go battery checker.
- Microsoft Edge is recommended for Hardware Test Bench; the default browser is used if Edge is unavailable.

No Go, Python, .NET SDK or third-party PowerShell module is required on computers running the online menu. To compile the battery checker locally, use Build.bat with Go 1.23 or newer.

## Repository layout

    Launch.ps1
    Build.bat
    Create-ShortLink.ps1
    source/batterychecker.go
    tools/Hardware-Test-Bench.ps1
    tools/Laptop-Hardware-Info.ps1
    tools/BatteryChecker.exe
    tools/C-Shrink-Calculator.ps1
    .github/workflows/build-battery-checker.yml

## Native battery checker

The native Windows utility queries the Windows Battery Class Driver directly. It does not use WMI or powercfg for its main battery-capacity and cycle-count queries. The source is in source/batterychecker.go and uses the Go standard library only. Reports are stored locally in Documents\\Rafi Tech Toolkit; they are not uploaded to GitHub. Some values, especially cycle count, depend on what the battery firmware exposes.

GitHub Actions builds the x64 Windows executable when the Go source changes, runs `go vet`, validates PowerShell syntax, and refreshes the launcher's SHA-256 entry. The public-repository Windows runner build is intended to remain within GitHub's free usage.

## Hardware and partition notes

- Hardware Test Bench asks before applying optional preferences. The system-wide actions request administrator approval. It can show This PC, set the Windows region/time zone to Bangladesh, enable Windows Time synchronization and enable Microsoft's latest-updates preference. It does not disable Edge Sync.
- Laptop Hardware Report uses read-only Windows CIM/WMI queries. Firmware-reported CPU clocks are not guaranteed base/turbo specifications; Windows cannot reliably detect soldered RAM or guarantee upgrade slots on every model.
- C: Shrink Calculator performs arithmetic only. Actual shrinkable space may be lower than free space because of unmovable files. Check Disk Management and back up important data before changing partitions.

## Security

- Review remote source before running it. The PowerShell command `irm URL | iex` executes downloaded code in the current session.
- The launcher verifies each selected tool against a SHA-256 value stored in Launch.ps1 and retries transient download failures.
- Reports stay on the local computer. Do not commit private reports, serial dumps, passwords or API keys to this public repository.

## Updating

For each changed PowerShell utility, calculate its hash with:

    Get-FileHash .\\tools\\YourScript.ps1 -Algorithm SHA256

Update the corresponding hash in Launch.ps1 in the same commit. Changes to source/batterychecker.go trigger the Windows build workflow.
