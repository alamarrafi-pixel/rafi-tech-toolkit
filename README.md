# Rafi Tech Toolkit

A small, GitHub-hosted PowerShell menu for running your Windows hardware utilities on different Windows 10/11 PCs.

## Included menu

| Key | Tool | Purpose |
|---|---|---|
| `1` | Hardware Test Bench | Opens monitor, keyboard, touchscreen and left/right audio test pages. Also applies the existing test-bench settings (This PC icon, Bangladesh region/time zone, Windows Time sync and selected Edge/Windows Update policies). |
| `2` | Laptop Hardware Information | Compiles the included C# source using the .NET compiler available through Windows PowerShell, scans hardware, and saves a text report to the desktop. |
| `3` | Battery Health Checker | Runs the supplied battery diagnostic executable. |
| `4` | C: Shrink Calculator | Calculates the amount to enter into Disk Management's C: shrink field and copies the number to the clipboard. |
| `0` | Exit | Exits the toolkit from the main menu. After a tool closes, enter `0` to return to the home menu. |

The launcher downloads only the selected utility. It verifies the downloaded binary/source with a SHA-256 hash before running or compiling it. Downloaded files are kept in `%TEMP%\RafiTechToolkit`.

## Publish it on GitHub (free for a public repository)

1. Create a **public** GitHub repository named `rafi-tech-toolkit` under the connected account `alamarrafi-pixel`.
2. Upload the contents of this folder to the repository root. Keep the `tools`, `source`, and `docs` folders in place. The `$RepoOwner` value in `Launch.ps1` is already configured for this account.
3. Keep the repository name `rafi-tech-toolkit` and default branch `main`.
4. Your full PowerShell launcher URL will be:

   ```text
   https://raw.githubusercontent.com/alamarrafi-pixel/rafi-tech-toolkit/main/Launch.ps1
   ```

5. Create a shorter address with `Create-ShortLink.ps1`, or use the is.gd website. The script asks for your GitHub username and a preferred custom short name. Custom is.gd names must be 5-30 characters. Once created, is.gd links cannot be edited or redirected, so create the short link only after the repository URL is final.

## Commands

In **PowerShell** (replace the sample short URL with the one you created):

```powershell
irm https://is.gd/yourcode | iex
```

In **Command Prompt (CMD)**:

```cmd
powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://is.gd/yourcode | iex"
```

No toolkit installer, administrator setup, Python, Go, or third-party PowerShell module is required to open the menu. Individual utilities may request administrator approval for their own documented Windows changes.

## Important notes

- The repository must be public for these unauthenticated raw-file downloads to work.
- The menu requires internet access to fetch its script and the selected utility. The actual diagnostic program runs locally after it downloads.
- This is a remote-code launcher: `irm URL | iex` executes the PowerShell script returned by that URL. Use only your own trusted repository, inspect `Launch.ps1` before first use, and do not run a shortened URL unless you know where it points.
- The hardware-test utility may request UAC approval because it changes machine-wide Windows settings. Read `docs/BenchDiagLauncher-README.txt` for its behavior and limitations.
- The battery checker was supplied as a compiled EXE only; its source code was not present in the archive. It is included as supplied, but cannot be independently audited from this project.
- The sample battery report from the archive was deliberately not included because it contained a computer name and battery serial number.
- The original LaptopInfo source attempted to add/connect a Wi-Fi profile with an embedded password. That network-changing section was removed. The included source only checks current Wi-Fi status and gathers hardware information; it does not create Wi-Fi profiles or change networks. Its CPU/RAM/upgradeability reference mappings are estimates and should be checked against the laptop manufacturer's specifications.
- The supplied battery checker and C: shrink helper are 64-bit Windows executables. The hardware test bench includes both 32-bit and 64-bit versions.
- The C: Shrink Calculator performs arithmetic only. It cannot guarantee that Windows can shrink the full calculated amount; check Disk Management's available shrink space and back up important data before resizing partitions.
- Unsigned executables can trigger Windows SmartScreen or antivirus warnings. Verify the source and decide whether to allow each executable on your own systems.

## Updating a tool

Replace the relevant file in `tools/` or `source/` in your GitHub repository. Then update its SHA-256 entry in `Launch.ps1` using:

```powershell
Get-FileHash .\tools\YourTool.exe -Algorithm SHA256
```

For `LaptopInfo.cs`, calculate the hash using its path under `source`. Commit both the updated file and matching hash. The next run will download the updated asset.

## Project structure

```text
Rafi-Tech-Toolkit/
├── Launch.ps1
├── Create-ShortLink.ps1
├── README.md
├── tools/
│   ├── BatteryChecker.exe
│   ├── BenchDiagLauncher-x64.exe
│   ├── BenchDiagLauncher-x86.exe
│   └── C-Shrink-Helper.exe
├── source/
│   ├── BenchDiagLauncher.go
│   ├── LaptopInfo.cs
│   └── c_shrink_helper.go
└── docs/
    ├── BenchDiagLauncher-README.txt
    └── C-Shrink-Helper-README.txt
```
