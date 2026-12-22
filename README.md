# Rafi Tech Toolkit

A GitHub-hosted PowerShell menu for Windows 10/11. It downloads only the selected tool, checks its SHA-256, and runs it locally.

## Menu

| Key | Tool | Purpose |
|---|---|---|
| 1 | Hardware Test Bench | Opens monitor, keyboard, touchscreen and left/right audio tests. Offers the optional Windows setup actions used by the original test bench. |
| 2 | Laptop Hardware Information | Creates a read-only hardware report covering CPU, RAM, GPU, motherboard, BIOS, storage, battery and network. |
| 3 | Battery Health Checker | Reads battery capacity where Windows exposes it and creates a detailed Windows battery report. |
| 4 | C: Shrink Calculator | Calculates the MB shrink amount and copies it to the clipboard. It does not resize partitions. |
| 0 | Exit | Exits the menu. After a tool finishes, enter 0 to return home. |

## Run it

PowerShell:

    irm https://raw.githubusercontent.com/alamarrafi-pixel/rafi-tech-toolkit/main/Launch.ps1 | iex

CMD:

    powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/alamarrafi-pixel/rafi-tech-toolkit/main/Launch.ps1 | iex"

After publishing, create a shorter is.gd alias with Create-ShortLink.ps1.

## Requirements

- Windows 10 or Windows 11.
- Windows PowerShell 5.1 or newer.
- Internet access for launcher and tool downloads.
- Microsoft Edge is recommended for Hardware Test Bench; it falls back to the default browser if Edge is unavailable.

No separate installer, Python, Go, .NET SDK, or third-party PowerShell module is required.

## Security notes

- Review the source scripts before running them. irm URL piped to iex executes downloaded PowerShell code.
- Every downloaded tool is checked against a SHA-256 value stored in Launch.ps1.
- Hardware Test Bench asks before applying machine-wide settings and requests Windows administrator approval. It can change time zone/time service and Edge/Windows Update policy settings; skip those actions if you do not want them.
- Battery checking is implemented with Windows WMI and powercfg. The original supplied BatteryChecker.exe did not include source code, so this script-based version avoids that opaque executable.
- Laptop Hardware Information uses read-only Windows CIM/WMI queries and writes a text report to the Desktop.
- C: Shrink Calculator is arithmetic only. It cannot guarantee Windows will permit that amount of shrinkage; check Disk Management and back up important data before changing partitions.

## Updating

When changing a hosted script, run:

    Get-FileHash .\tools\YourScript.ps1 -Algorithm SHA256

Update the matching hash in Launch.ps1 in the same commit.
