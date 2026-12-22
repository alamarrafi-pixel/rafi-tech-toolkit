# Rafi Tech Toolkit

A GitHub-hosted Windows 10/11 command-line toolkit. Start it from PowerShell on any Windows PC with an internet connection. It downloads only the selected utility and checks its SHA-256 before running it.

## Menu

| Key | Utility | What it does |
|---|---|---|
| `1` | Hardware Test Bench | Opens the monitor, keyboard, touchscreen and left/right headphone tests. Optional Windows setup actions run only after you approve them. The current menu uses the PowerShell implementation, which does not disable Edge Sync. |
| `2` | Laptop Hardware Information | Downloads the original C# hardware reporter, verifies it, and compiles it locally using Windows PowerShell/.NET. The report includes system identity, CPU, RAM, graphics, display, storage/S.M.A.R.T. information and network status where Windows and the hardware expose them. |
| `3` | Battery Health Checker | Runs the newer native Windows Battery Class Driver utility. It reports design capacity, full-charge capacity, battery health and additional battery data when the firmware exposes it. |
| `4` | C: Shrink Calculator | Runs the original native helper. It calculates the amount to keep on C: and the corresponding shrink amount in MB, then copies the result to the clipboard. It never resizes a partition. |
| `0` | Exit | Leaves the toolkit. After a utility finishes, enter `0` to return to the home menu. |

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

## Additional security and activation options

- Menu option 5 lists Microsoft Defender Antivirus exclusions, saves a JSON and available registry backup under `Documents\Rafi Tech Toolkit\Security Backups`, and asks for explicit confirmation before removing them. It uses Microsoft's `Remove-MpPreference` cmdlet, checks the standard local and policy registry locations, and can optionally request a Defender Full Scan. It does not disable Defender or bypass Tamper Protection. Protected, managed, or inaccessible entries may remain and are reported.
- Menu option 6 opens the current Microsoft Activation Scripts (MAS) menu in a separate PowerShell window only after the user types `RUN MAS`. MAS is a third-party project, not a Microsoft product. Review its source and activation methods before running it.

## Requirements

- Windows 10 or Windows 11.
- Windows PowerShell 5.1 or newer.
- Internet access to download the launcher assets.
- 64-bit Windows for the native battery checker and C: shrink helper. The hardware test bench script also works on supported 32-bit PowerShell systems.
- The laptop reporter compiles locally with Windows PowerShell and the .NET Framework components available on supported Windows installations.

You do not need to install Go, Python, or a separate toolkit package on the computer where you use the menu.

## Repository layout

```text
Launch.ps1
Create-ShortLink.ps1
Build.bat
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

The older native hardware-bench binaries are retained in the repository for reference; the menu uses the newer PowerShell hardware-bench script so it does not apply the old Edge Sync policy.

## Battery checker

The native battery utility queries the Windows Battery Class Driver rather than relying on `powercfg`, WMI, or an HTML battery report for its main capacity and cycle queries. It is built for Windows x64 using Go's standard library. The source is `source/batterychecker.go`.

The report is saved locally under `Documents\Rafi Tech Toolkit\Battery_Report.txt`. Some fields, including cycle count, depend on what the battery firmware exposes. Battery reports are not uploaded to GitHub.

When `source/batterychecker.go` changes on the `main` branch, GitHub Actions builds the Windows x64 executable, updates its SHA-256 entry in `Launch.ps1`, and commits both generated files.

## Hardware and partition notes

- The Hardware Test Bench asks before applying optional Windows preferences. The current script can show This PC, set the Windows home region and time zone to Bangladesh, enable Windows Time synchronization, and set the Windows Update latest-updates preference. Machine-wide settings require administrator approval. It does not disable Edge Sync.
- Laptop Hardware Information uses the original C# reporter. Values such as SMART health, CPU base/boost clocks and RAM upgradeability depend on the system's firmware, drivers and exposed interfaces; treat unavailable values as unknown rather than as a hardware fault.
- The C: helper performs arithmetic only. Windows may allow less shrinkage than free space suggests because of unmovable system files. Review Disk Management and back up important data before changing partitions manually.

## Security

- The launcher downloads the selected file from this public repository and verifies its SHA-256 before execution.
- The launcher uses the raw GitHub file URL without an extra query string. It does not run tools until their hashes match the values stored in `Launch.ps1`.
- Review the public source before running remote code. The `irm ... | iex` command executes the downloaded launcher in the current PowerShell session.
- Reports are saved locally; the toolkit does not send them to GitHub.
- Never commit passwords, API keys, private reports or other secrets to this public repository.
