C SHRINK HELPER
===============

Version 1.4.0 portable Windows x64 console utility for calculating the amount to enter in
Disk Management > Shrink C: > "Enter the amount of space to shrink in MB".

FILES
-----
C-Shrink-Helper.exe   Ready-to-run standalone Windows x64 executable.
c_shrink_helper.go   Source code for review or rebuilding.
build-windows.bat    Optional rebuild script (requires Go SDK; not needed to run).

USE
---
1. Run C-Shrink-Helper.exe from your technician USB/toolkit folder.
2. The app detects C: and displays total size and current used space.
3. Enter how many GB you want to KEEP on C: and press Enter.
4. The numbered CLASS 02 result shows the exact integer shrink amount and copies it to the clipboard.
5. In Disk Management, paste it with Ctrl+V in the shrink amount field.
6. Press Enter at the app's final prompt to calculate again, or type Q and
   press Enter to quit. You can also type Q at the size prompt to quit.

CALCULATION
-----------
- 1 MB = 1,048,576 bytes; 1 GB = 1,024 MB.
- Total MB is the detected C: capacity divided by 1,048,576 and rounded down
  to a whole MB.
- Keep MB = round(entered GB * 1,024) to the nearest whole MB.
- Shrink MB = total MB - keep MB.
- The clipboard receives only the digits (no thousands separators).

IMPORTANT
---------
This computes the requested arithmetic; it cannot guarantee Windows will
allow the full amount to be shrunk. Unmovable files, filesystem metadata, and
Windows configuration can limit the available shrink space. Compare the
result with the available shrink space shown by Disk Management before making
partition changes. Back up important data before resizing partitions.

COMPATIBILITY
-------------
Built as a standalone Windows x64 console executable. No external runtime or
installation is required on the target PC. It uses Windows system APIs only.

To rebuild from source on a Windows PC with the Go SDK installed, run
build-windows.bat. The Go SDK is only needed for rebuilding, not running.
