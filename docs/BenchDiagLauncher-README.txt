BENCHDIAG LAUNCHER
Windows 10 / Windows 11 hardware test bench helper

FILES
- BenchDiagLauncher-x64.exe  Use on 64-bit Windows 10/11 (recommended).
- BenchDiagLauncher-x86.exe  Use only on 32-bit Windows 10.
- BenchDiagLauncher.go       Source code.

HOW TO USE
1. Copy the EXE for your Windows architecture to the test bench PC.
2. Run it normally. Do not manually choose Run as administrator; the tool requests
   administrator approval only for the system-wide settings it needs.
3. Approve the Windows UAC prompt.
4. The utility opens Microsoft Edge with four tabs:
   - EIZO monitor test
   - Keyboard test
   - Touchscreen test
   - Left/right headphone audio test
5. Press Enter in the launcher window to close it. The Edge tabs remain open.

WHAT IT CONFIGURES
- Shows the This PC icon on the current user's desktop.
- Sets the current user's Windows home location / country or region to Bangladesh.
- Sets the Windows time zone to Bangladesh Standard Time (UTC+06:00).
- Sets Windows Time (W32Time) to Automatic, starts it, and requests an NTP resync.
- Hides Microsoft Edge's first-run welcome experience using Microsoft's
  HideFirstRunExperience browser policy, and also passes --no-first-run.
- Disables Edge cloud sync using the SyncDisabled policy so a sync-consent prompt
  won't interrupt the test launch. This is a machine policy on the test PC.
- Enables the Windows Update policy AllowOptionalContent=1. This selects automatic
  optional updates including controlled feature rollouts (CFRs), which is the
  policy-controlled equivalent of enabling "Get the latest updates as soon as
  they're available" on supported Windows versions.
- Launches Edge with a dedicated profile at:
  %LOCALAPPDATA%\BenchDiagLauncher\EdgeProfile
  This avoids reusing or modifying an existing personal Edge profile.

IMPORTANT NOTES
- A UAC administrator approval is required for the machine-wide policy, time zone,
  and Windows Time service changes. If approval is cancelled, user-level settings
  may still be applied and Edge will still be launched, but machine-wide settings
  will be skipped.
- The immediate time sync needs a working network and an available time server. If
  the resync fails, the utility reports a warning; use Settings > Date & time >
  Sync now when the network is available.
- The Windows Update policy is supported by Windows 11 22H2 with KB5029351 or later,
  and Windows 10 22H2 with KB5032278 or a later cumulative update. Older builds may
  ignore it. Windows 10 reached end of support on October 14, 2025; this option
  does not restore normal Windows 10 support or guarantee that updates are offered.
- The region command changes the country/home-location setting, not Windows display
  language, keyboard layout, or regional number/date formatting.
- The Edge first-run policy is machine-wide and applies to Edge launches on this PC.
- The EXEs are unsigned. Windows SmartScreen or antivirus may display a warning for
  an unfamiliar utility; verify the source before running it.

To reset the dedicated Edge profile, close its Edge windows and delete the
BenchDiagLauncher folder inside %LOCALAPPDATA%.
