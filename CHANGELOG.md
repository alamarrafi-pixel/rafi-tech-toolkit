# Changelog

## 1.4.0 — 2026-12-22

### Interface and output
- Reorganized the main menu into four numbered classes: diagnostics, hardware inventory, storage utilities, and security/Windows.
- Kept tool IDs 1–6 mapped to their existing utilities; `00`/`0` exits and `00`/`0` returns to the menu after a tool.
- Added structured class and field identifiers to laptop, battery, storage and Defender output.
- Sorted detected devices and exclusion entries by stable labels to make output order repeatable.

### Build and integrity
- Updated Battery Checker report formatting and version to 1.2.0.
- Updated the native C: Shrink Helper text layout without changing its calculation or clipboard behavior.
- Extended the Windows build workflow and `Build.bat` to build both native x64 utilities.
- Extended automatic SHA-256 refresh to the native executables and changed text assets used by the launcher.

### Compatibility and behavior
- Existing tool numbers and user confirmation prompts remain in place.
- Hardware tests, Defender cleanup protections, optional Windows preferences, battery queries, and partition-calculation behavior are preserved.
- No partition, Defender, BIOS, or firmware changes are performed automatically by the new menu or report formatting.
