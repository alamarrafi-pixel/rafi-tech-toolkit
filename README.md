# Rafi Tech Toolkit

**Version 1.4.0** — a Windows 10/11 technician toolkit launched from PowerShell. It downloads only the selected utility and checks its SHA-256 before running it.

## Numbered tool index

| Class | Tool number | Utility | Purpose |
|---|---:|---|---|
| 01 — Diagnostics | `01` | Hardware Test Bench | Opens monitor, keyboard, touchscreen and left/right headphone tests. Optional Windows setup actions run only after approval. |
| 02 — Hardware inventory | `02` | Laptop Hardware Information | Collects system identity, CPU, RAM, graphics, display, storage and connectivity details. |
| 02 — Hardware inventory | `03` | Battery Health Checker | Reads design capacity, full-charge capacity, battery health and cycle count through the Windows Battery Class Driver. |
| 03 — Storage utilities | `04` | C: Shrink Calculator | Calculates the requested shrink amount in MB and copies the number. It never resizes a partition. |
| 04 — Security and Windows | `05` | Defender Exclusion Cleanup | Backs up the current exclusion list, requests explicit confirmation before removal, verifies the result and optionally starts a Full Scan. |
| 04 — Security and Windows | `06` | Microsoft Activation Scripts (MAS) | Opens the third-party MAS menu in a separate PowerShell window after the user chooses this option. |
| — | `00` | Exit | Returns to the caller. |

The menu groups tools by class and keeps their original action numbers. Enter either `1` or `01` for the first tool. Enter `0` or `00` to exit.

## Quick start

PowerShell:

```powershell
irm https://raw.githubusercontent.com/alamarrafi-pixel/rafi-tech-toolkit/main/Launch.ps1 | iex
```

CMD:

```cmd
powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/alamarrafi-pixel/rafi-tech-toolkit/main/Launch.ps1 | iex"
```

Short address:

```powershell
irm https://v.gd/rafi7 | iex
```

The direct GitHub command is the fallback if the short-link service is unavailable.

## Version 1.4.0 update

- Reworked the launcher into numbered classes with a consistent, compact home screen.
- Kept the original tool actions and confirmations; existing choices `1` through `6` still launch the same utilities.
- Added hierarchical class and field numbers to hardware, battery, storage and Defender output.
- Sorted multi-device and exclusion entries consistently so repeated reports are easier to compare.
- Updated the native battery and C: shrink utilities and extended the build workflow to build both x64 executables and refresh all launcher hashes.

## Additional security and activation options

- Menu option `05` lists Microsoft Defender Antivirus exclusions, saves a JSON and available registry backup under `Documents\Rafi Tech Toolkit\Security Backups`, and asks for explicit confirmation before removing them. It uses Microsoft's `Remove-MpPreference` cmdlet, checks the standard local and policy registry locations, and can optionally request a Defender Full Scan. It does not disable Defender or bypass Tamper Protection. Protected, managed, or inaccessible entries may remain and are reported.
- Menu option `06` opens the current Microsoft Activation Scripts (MAS) menu in a separate PowerShell window only after the user chooses it. MAS is a third-party project, not a Microsoft product. Review its source and activation methods before running it.

## Requirements

- Windows 10 or Windows 11.
- Windows PowerShell 5.1 or newer.
- Internet access to download the launcher assets.
- 64-bit Windows for the native battery checker and C: shrink helper. The hardware test bench script also works on supported 32-bit PowerShell systems.
- The laptop reporter compiles locally with Windows PowerShell/.NET Framework components available on supported Windows installations.

You do not need to install Go, Python, or a separate toolkit package on the computer where you use the menu. Go is needed only when rebuilding the native executables.

## Repository layout

```text
Launch.ps1
Create-ShortLink.ps1
Build.bat
CHANGELOG.md
source/
  BenchDiagLauncher.go
  LaptopInfo.cs
  batterychecker.go
  c_shrink_helper.go
tools/
  BatteryChecker.exe
  BenchDiagLauncher-x64.exe
  BenchDiagLauncher-x86.exe
  C-Shrink-Helper.exe
  Hardware-Test-Bench.ps1
  Laptop-Hardware-Info.ps1
  C-Shrink-Calculator.ps1
  Security-Exclusion-Cleanup.ps1
.github/workflows/
  build-battery-checker.yml
```

The older native hardware-bench binaries are retained in the repository for reference; the menu uses the PowerShell hardware-bench script so it does not apply the old Edge Sync policy.

## Reports and data handling

- The laptop hardware report is saved to the Desktop as `LaptopInfo_yyyyMMdd_HHmmss.txt`.
- The battery report is saved under `Documents\Rafi Tech Toolkit\Battery_Report.txt`.
- Defender exclusion backups are saved under `Documents\Rafi Tech Toolkit\Security Backups` before a confirmed cleanup.
- Reports and backups remain local. The toolkit does not upload device reports to GitHub.
- Fields depend on Windows, firmware and driver exposure. A missing value means Windows did not report it; it should not be interpreted as a hardware fault.

## Hardware and partition notes

- The Hardware Test Bench asks before applying optional Windows preferences. Machine-wide settings require Windows UAC approval. It does not disable Edge Sync.
- Laptop Hardware Information performs read-only hardware queries. Some values depend on firmware and driver support; treat unavailable values cautiously.
- Battery Checker queries the Windows Battery Class Driver. Cycle count and serial data depend on the battery firmware.
- The C: helper performs arithmetic only. Windows may allow less shrinkage than free space suggests because of unmovable system files. Review Disk Management and back up important data before changing partitions manually.

## Security

- The launcher downloads the selected file from this public repository and verifies its SHA-256 before execution.
- The launcher uses the raw GitHub file URL without an extra query string. It does not run tools until their hashes match the values stored in `Launch.ps1`.
- Review the public source before running remote code. The `irm ... | iex` command executes the downloaded launcher in the current PowerShell session.
- The repository is public; do not commit passwords, API keys, private reports, or other secrets.
