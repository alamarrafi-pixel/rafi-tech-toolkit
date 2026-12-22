// BenchDiag Launcher - Windows 10/11 hardware test bench helper.
// Applies requested Windows settings and opens the diagnostic pages in Edge.
package main

import (
	"encoding/base64"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strings"
	"syscall"
	"unicode/utf16"
	"unsafe"
)

const (
	regOptionNonVolatile = 0
	keyCreateSubKey      = 0x0004
	keySetValue          = 0x0002
	regDword             = 4

	hkeyCurrentUser  = uintptr(0x80000001)
	seeMaskNoClose   = 0x00000040
	seeMaskNoConsole = 0x00008000
	swHide           = 0
	waitInfinite     = 0xFFFFFFFF
)

var (
	advapi32          = syscall.NewLazyDLL("advapi32.dll")
	regCreateKeyExW   = advapi32.NewProc("RegCreateKeyExW")
	regSetValueExW    = advapi32.NewProc("RegSetValueExW")
	regCloseKey       = advapi32.NewProc("RegCloseKey")
	shell32           = syscall.NewLazyDLL("shell32.dll")
	shellExecuteExW   = shell32.NewProc("ShellExecuteExW")
	kernel32          = syscall.NewLazyDLL("kernel32.dll")
	waitForSingle     = kernel32.NewProc("WaitForSingleObject")
	getExitCode       = kernel32.NewProc("GetExitCodeProcess")
	closeHandle       = kernel32.NewProc("CloseHandle")
)

var diagnosticURLs = []string{
	"https://www.eizo.be/monitor-test/",
	"https://en.key-test.ru/",
	"https://www.onlinemictest.com/touch-screen-test/",
	"https://www.youtube.com/watch?v=6TWJaFD6R2s&pp=ygUUaGVhZHBob25lIGxlZnQgcmlnaHQ%3D",
}

type shellExecuteInfo struct {
	cbSize       uint32
	fMask        uint32
	hwnd         uintptr
	lpVerb       *uint16
	lpFile       *uint16
	lpParameters *uint16
	lpDirectory  *uint16
	nShow        int32
	hInstApp     uintptr
	lpIDList     uintptr
	lpClass      *uint16
	hkeyClass    uintptr
	dwHotKey     uint32
	hIcon        uintptr
	hProcess     uintptr
}

func main() {
	fmt.Println("============================================================")
	fmt.Println(" BENCHDIAG LAUNCHER  |  Windows 10 / 11")
	fmt.Println("============================================================")
	fmt.Println("Preparing this PC for hardware diagnostics...")
	fmt.Println()

	fmt.Print("[1/4] Enabling the This PC desktop icon... ")
	if err := enableThisPCIcon(); err != nil {
		fmt.Printf("WARNING (%v)\n", err)
	} else {
		refreshExplorerSettings()
		fmt.Println("OK")
	}

	fmt.Print("[2/4] Setting the current user's region to Bangladesh... ")
	if err := setUserRegionBangladesh(); err != nil {
		fmt.Printf("WARNING (%v)\n", err)
	} else {
		fmt.Println("OK")
	}

	fmt.Println("[3/4] Applying system-wide settings (Windows will request administrator approval)...")
	machineLog, machineErr := applyMachineSettings()
	for _, line := range machineLog {
		fmt.Println("      " + line)
	}
	if machineErr != nil {
		fmt.Printf("      WARNING: %v\n", machineErr)
		fmt.Println("      The diagnostic pages will still be opened.")
	}

	fmt.Print("\n[4/4] Opening the four test pages in Microsoft Edge... ")
	edgePath, err := findEdge()
	if err != nil {
		fmt.Printf("FAILED (%v)\n", err)
		fmt.Println("Microsoft Edge could not be found. Install/repair Edge, then run this tool again.")
		pause()
		return
	}

	profileDir := filepath.Join(os.Getenv("LOCALAPPDATA"), "BenchDiagLauncher", "EdgeProfile")
	if err := os.MkdirAll(profileDir, 0o755); err != nil {
		fmt.Printf("WARNING (could not create the dedicated Edge profile: %v)\n", err)
		profileDir = ""
	}

	args := []string{"--no-first-run", "--no-default-browser-check", "--new-window"}
	if profileDir != "" {
		args = append(args, "--user-data-dir="+profileDir)
	}
	args = append(args, diagnosticURLs...)
	cmd := exec.Command(edgePath, args...)
	if err := cmd.Start(); err != nil {
		fmt.Printf("FAILED (%v)\n", err)
	} else {
		fmt.Println("OK")
		fmt.Println("      Opened: Monitor | Keyboard | Touchscreen | Left/Right audio")
	}

	fmt.Println("\nSetup finished. You can keep this window open while testing.")
	fmt.Println("Press Enter to close this launcher; the Edge tabs will remain open.")
	pause()
}

func enableThisPCIcon() error {
	const desktopIconGUID = "{20D04FE0-3AEA-1069-A2D8-08002B30309D}"
	paths := []string{
		`Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel`,
		`Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\ClassicStartMenu`,
	}
	for _, path := range paths {
		if err := setRegistryDword(hkeyCurrentUser, path, desktopIconGUID, 0); err != nil {
			return err
		}
	}
	return nil
}

func setRegistryDword(root uintptr, subKey, valueName string, value uint32) error {
	keyPtr, err := syscall.UTF16PtrFromString(subKey)
	if err != nil {
		return err
	}
	namePtr, err := syscall.UTF16PtrFromString(valueName)
	if err != nil {
		return err
	}
	var key uintptr
	var disposition uint32
	status, _, _ := regCreateKeyExW.Call(
		root,
		uintptr(unsafe.Pointer(keyPtr)),
		0,
		0,
		regOptionNonVolatile,
		keyCreateSubKey|keySetValue,
		0,
		uintptr(unsafe.Pointer(&key)),
		uintptr(unsafe.Pointer(&disposition)),
	)
	if status != 0 {
		return syscall.Errno(status)
	}
	defer regCloseKey.Call(key)

	status, _, _ = regSetValueExW.Call(
		key,
		uintptr(unsafe.Pointer(namePtr)),
		0,
		regDword,
		uintptr(unsafe.Pointer(&value)),
		unsafe.Sizeof(value),
	)
	runtime.KeepAlive(&value)
	if status != 0 {
		return syscall.Errno(status)
	}
	return nil
}

func refreshExplorerSettings() {
	// This refreshes per-user shell parameters without force-closing Explorer.
	cmd := exec.Command("rundll32.exe", "user32.dll,UpdatePerUserSystemParameters")
	cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true}
	_ = cmd.Run()
}

func setUserRegionBangladesh() error {
	ps := powershellPath()
	cmd := exec.Command(ps, "-NoLogo", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-Command", "Set-WinHomeLocation -GeoId 23 -ErrorAction Stop")
	cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true}
	if output, err := cmd.CombinedOutput(); err != nil {
		msg := strings.TrimSpace(string(output))
		if msg != "" {
			return fmt.Errorf("%w: %s", err, msg)
		}
		return err
	}
	return nil
}

func applyMachineSettings() ([]string, error) {
	logFile, err := os.CreateTemp(os.TempDir(), "BenchDiag-machine-*.log")
	if err != nil {
		return nil, err
	}
	logPath := logFile.Name()
	_ = logFile.Close()
	defer os.Remove(logPath)

	quotedLog := strings.ReplaceAll(logPath, "'", "''")
	script := fmt.Sprintf(`
$ErrorActionPreference = 'Stop'
$results = New-Object System.Collections.Generic.List[string]
$hadFailure = $false

try {
    New-Item -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Force | Out-Null
    New-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name 'HideFirstRunExperience' -PropertyType DWord -Value 1 -Force | Out-Null
    New-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name 'SyncDisabled' -PropertyType DWord -Value 1 -Force | Out-Null
    $results.Add('OK: Edge first-run welcome and sync consent prompts suppressed (Edge sync disabled)')
} catch {
    $hadFailure = $true
    $results.Add('FAILED: Edge first-run policy - ' + $_.Exception.Message)
}

try {
    New-Item -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -Force | Out-Null
    New-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -Name 'AllowOptionalContent' -PropertyType DWord -Value 1 -Force | Out-Null
    $results.Add('OK: Windows Update early-access/optional-content policy enabled')
} catch {
    $hadFailure = $true
    $results.Add('FAILED: Windows Update policy - ' + $_.Exception.Message)
}

try {
    Set-TimeZone -Id 'Bangladesh Standard Time' -ErrorAction Stop
    $results.Add('OK: Time zone set to Bangladesh Standard Time (UTC+06:00)')
} catch {
    $hadFailure = $true
    $results.Add('FAILED: Bangladesh time zone - ' + $_.Exception.Message)
}

try {
    Set-Service -Name 'W32Time' -StartupType Automatic -ErrorAction Stop
    Start-Service -Name 'W32Time' -ErrorAction Stop
    $results.Add('OK: Windows Time service set to Automatic and started')
} catch {
    $hadFailure = $true
    $results.Add('FAILED: Windows Time service - ' + $_.Exception.Message)
}

try {
    $sync = Start-Process -FilePath (Join-Path $env:windir 'System32\w32tm.exe') -ArgumentList '/resync /force' -Wait -PassThru -WindowStyle Hidden
    if ($sync.ExitCode -eq 0) {
        $results.Add('OK: Time synchronization request completed')
    } else {
        $results.Add('WARNING: Time service is enabled, but the immediate NTP sync failed (check internet/network and try Sync now in Date & time)')
    }
} catch {
    $results.Add('WARNING: Could not trigger immediate time synchronization - ' + $_.Exception.Message)
}

$results | Set-Content -LiteralPath '%s' -Encoding UTF8
if ($hadFailure) { exit 1 } else { exit 0 }
`, quotedLog)

	encoded := base64.StdEncoding.EncodeToString(utf16LE(script))
	params := "-NoLogo -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -EncodedCommand " + encoded
	powershell := powershellPath()

	verbPtr, _ := syscall.UTF16PtrFromString("runas")
	filePtr, _ := syscall.UTF16PtrFromString(powershell)
	paramsPtr, _ := syscall.UTF16PtrFromString(params)
	info := shellExecuteInfo{
		cbSize:       uint32(unsafe.Sizeof(shellExecuteInfo{})),
		fMask:        seeMaskNoClose | seeMaskNoConsole,
		lpVerb:       verbPtr,
		lpFile:       filePtr,
		lpParameters: paramsPtr,
		nShow:        swHide,
	}
	ok, _, callErr := shellExecuteExW.Call(uintptr(unsafe.Pointer(&info)))
	if ok == 0 {
		if callErr != syscall.Errno(0) {
			return readLines(logPath), fmt.Errorf("administrator approval was not completed or PowerShell could not start: %w", callErr)
		}
		return readLines(logPath), errors.New("administrator approval was not completed or PowerShell could not start")
	}
	if info.hProcess == 0 {
		return readLines(logPath), errors.New("Windows did not return a process handle for the administrator task")
	}
	defer closeHandle.Call(info.hProcess)

	waitResult, _, waitErr := waitForSingle.Call(info.hProcess, waitInfinite)
	if waitResult != 0 {
		return readLines(logPath), fmt.Errorf("waiting for administrator setup failed: %v", waitErr)
	}
	var exitCode uint32
	gotCode, _, codeErr := getExitCode.Call(info.hProcess, uintptr(unsafe.Pointer(&exitCode)))
	if gotCode == 0 {
		return readLines(logPath), fmt.Errorf("could not read administrator setup result: %v", codeErr)
	}
	lines := readLines(logPath)
	if exitCode != 0 {
		return lines, fmt.Errorf("one or more system settings could not be applied (PowerShell exit code %d)", exitCode)
	}
	return lines, nil
}

func utf16LE(s string) []byte {
	words := utf16.Encode([]rune(s))
	out := make([]byte, len(words)*2)
	for i, w := range words {
		out[2*i] = byte(w)
		out[2*i+1] = byte(w >> 8)
	}
	return out
}

func powershellPath() string {
	root := os.Getenv("SystemRoot")
	if root == "" {
		root = `C:\Windows`
	}
	candidate := filepath.Join(root, "System32", "WindowsPowerShell", "v1.0", "powershell.exe")
	if _, err := os.Stat(candidate); err == nil {
		return candidate
	}
	return "powershell.exe"
}

func readLines(path string) []string {
	data, err := os.ReadFile(path)
	if err != nil {
		return nil
	}
	content := strings.TrimPrefix(string(data), "\ufeff")
	content = strings.TrimSpace(content)
	if content == "" {
		return nil
	}
	return strings.Split(content, "\n")
}

func findEdge() (string, error) {
	candidates := []string{
		filepath.Join(os.Getenv("ProgramFiles(x86)"), "Microsoft", "Edge", "Application", "msedge.exe"),
		filepath.Join(os.Getenv("ProgramFiles"), "Microsoft", "Edge", "Application", "msedge.exe"),
		filepath.Join(os.Getenv("LOCALAPPDATA"), "Microsoft", "Edge", "Application", "msedge.exe"),
		`C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe`,
		`C:\Program Files\Microsoft\Edge\Application\msedge.exe`,
	}
	seen := make(map[string]bool)
	for _, candidate := range candidates {
		if candidate == "" || seen[strings.ToLower(candidate)] {
			continue
		}
		seen[strings.ToLower(candidate)] = true
		if info, err := os.Stat(candidate); err == nil && !info.IsDir() {
			return candidate, nil
		}
	}
	if p, err := exec.LookPath("msedge.exe"); err == nil {
		return p, nil
	}
	return "", errors.New("msedge.exe was not found in the standard installation paths")
}

func pause() {
	fmt.Print("\n")
	_, _ = fmt.Scanln()
}
