// C Shrink Helper - a standalone Windows console utility.
// No third-party packages or runtime installation are required.
// Build (from Windows or cross-compile): GOOS=windows GOARCH=amd64 go build -trimpath -ldflags="-s -w" -o C-Shrink-Helper.exe c_shrink_helper.go

package main

import (
	"fmt"
	"math"
	"os"
	"strconv"
	"strings"
	"syscall"
	"time"
	"unicode/utf16"
	"unsafe"
)

const (
	bytesPerMB    = uint64(1024 * 1024)
	bytesPerGB    = uint64(1024 * 1024 * 1024)
	cfUnicodeText = uintptr(13)
	gmemMoveable  = uintptr(0x0002)
)

var (
	kernel32 = syscall.NewLazyDLL("kernel32.dll")
	user32   = syscall.NewLazyDLL("user32.dll")

	getDiskFreeSpaceExW = kernel32.NewProc("GetDiskFreeSpaceExW")
	globalAlloc         = kernel32.NewProc("GlobalAlloc")
	globalLock          = kernel32.NewProc("GlobalLock")
	globalUnlock        = kernel32.NewProc("GlobalUnlock")
	globalFree          = kernel32.NewProc("GlobalFree")
	openClipboard       = user32.NewProc("OpenClipboard")
	emptyClipboard      = user32.NewProc("EmptyClipboard")
	setClipboardData    = user32.NewProc("SetClipboardData")
	closeClipboard      = user32.NewProc("CloseClipboard")
)

type driveInfo struct {
	totalBytes uint64
	usedBytes  uint64
	totalMB    int64
}

func main() {
	if err := run(); err != nil {
		setColor("red")
		fmt.Printf("\nERROR: %v\n", err)
		resetColor()
		fmt.Print("Press ENTER to close...")
		_, _ = fmt.Scanln()
		os.Exit(1)
	}
}

func run() error {
	info, err := getCDriveInfo()
	if err != nil {
		return err
	}

	fmt.Println()
	setColor("cyan")
	fmt.Println("============================================================")
	setColor("white")
	fmt.Println("                    C: SHRINK HELPER")
	fmt.Println("                       Version 1.4.0")
	setColor("cyan")
	fmt.Println("============================================================")
	resetColor()
	fmt.Println("CLASS 00 | DRIVE STATUS")
	fmt.Printf("00.01 Drive detected : C:\\\n")
	fmt.Printf("00.02 Total size     : %s MB  (%s GB)\n", commaInt(info.totalMB), formatGB(float64(info.totalMB)/1024.0))
	fmt.Printf("00.03 Currently used : %s GB\n", formatGB(float64(info.usedBytes)/float64(bytesPerGB)))
	fmt.Println("------------------------------------------------------------")
	fmt.Println("CLASS 01 | INPUT")
	fmt.Println("Enter the size you want to KEEP on C: (in GB).")
	fmt.Println("Example: 120 or 120.5")

	for {
		fmt.Println()
		setColor("yellow")
		fmt.Print("GB to KEEP on C: > ")
		resetColor()
		var input string
		if _, err := fmt.Scanln(&input); err != nil {
			if err.Error() == "unexpected newline" {
				continue
			}
			return fmt.Errorf("could not read input: %w", err)
		}
		input = strings.TrimSpace(input)
		if strings.EqualFold(input, "q") || strings.EqualFold(input, "quit") || strings.EqualFold(input, "exit") {
			return nil
		}

		targetMB, err := validateAndConvert(input, info.totalMB)
		if err != nil {
			setColor("red")
			fmt.Printf("Invalid value: %v\n", err)
			resetColor()
			fmt.Println("Please enter a positive number of GB, or Q to quit.")
			continue
		}

		shrinkMB := info.totalMB - targetMB
		targetBytes := uint64(targetMB) * bytesPerMB

		fmt.Println()
		setColor("cyan")
		fmt.Println("CLASS 02 | CALCULATION RESULT")
		resetColor()
		fmt.Printf("02.01 Current C: size : %s MB\n", commaInt(info.totalMB))
		fmt.Printf("02.02 Keep on C:       : %s MB  (%s GB)\n", commaInt(targetMB), formatGB(float64(targetMB)/1024.0))
		setColor("green")
		fmt.Printf("02.03 SHRINK AMOUNT    : %s MB\n", commaInt(shrinkMB))
		resetColor()

		if targetBytes < info.usedBytes {
			setColor("red")
			fmt.Printf("WARNING: The requested C: size is smaller than the currently used space (%s GB).\n", formatGB(float64(info.usedBytes)/float64(bytesPerGB)))
			fmt.Println("This target cannot contain the data currently on the drive.")
			resetColor()
		}

		if err := copyToClipboard(strconv.FormatInt(shrinkMB, 10)); err != nil {
			setColor("red")
			fmt.Printf("Clipboard copy failed: %v\n", err)
			fmt.Println("You can still select and copy the SHRINK BY number above.")
			resetColor()
		} else {
			setColor("green")
			fmt.Println("Copied to clipboard. In Disk Management, press Ctrl+V in the shrink amount field.")
			resetColor()
		}

		fmt.Println()
		setColor("darkgray")
		fmt.Println("Note: Windows may allow less shrinkage because of unmovable files.")
		fmt.Println("Check Disk Management's available shrink space before applying changes.")
		resetColor()
		fmt.Println("------------------------------------------------------------")
		fmt.Print("Press ENTER to calculate again, or type Q then ENTER to quit: ")
		var choice string
		if _, err := fmt.Scanln(&choice); err != nil && err.Error() != "unexpected newline" {
			return fmt.Errorf("could not read choice: %w", err)
		}
		if strings.EqualFold(strings.TrimSpace(choice), "q") || strings.EqualFold(strings.TrimSpace(choice), "quit") {
			return nil
		}
	}
}

func getCDriveInfo() (driveInfo, error) {
	path, err := syscall.UTF16PtrFromString("C:\\")
	if err != nil {
		return driveInfo{}, err
	}
	var availableToCaller, totalBytes, totalFreeBytes uint64
	r, _, callErr := getDiskFreeSpaceExW.Call(
		uintptr(unsafe.Pointer(path)),
		uintptr(unsafe.Pointer(&availableToCaller)),
		uintptr(unsafe.Pointer(&totalBytes)),
		uintptr(unsafe.Pointer(&totalFreeBytes)),
	)
	if r == 0 {
		if callErr != syscall.Errno(0) {
			return driveInfo{}, fmt.Errorf("cannot read C: drive size: %v", callErr)
		}
		return driveInfo{}, fmt.Errorf("cannot read C: drive size")
	}
	if totalBytes == 0 {
		return driveInfo{}, fmt.Errorf("C: drive reports zero capacity")
	}
	usedBytes := totalBytes - totalFreeBytes
	totalMB := int64(totalBytes / bytesPerMB) // Floor to whole binary MB, matching the integer MB field used by Disk Management.
	if totalMB <= 0 {
		return driveInfo{}, fmt.Errorf("C: drive is too small to calculate")
	}
	return driveInfo{totalBytes: totalBytes, usedBytes: usedBytes, totalMB: totalMB}, nil
}

func validateAndConvert(input string, totalMB int64) (int64, error) {
	value, err := strconv.ParseFloat(strings.TrimSpace(input), 64)
	if err != nil || math.IsNaN(value) || math.IsInf(value, 0) {
		return 0, fmt.Errorf("enter a numeric GB value")
	}
	if value <= 0 {
		return 0, fmt.Errorf("the size must be greater than zero")
	}
	mbValue := value * 1024.0
	if math.IsInf(mbValue, 0) || mbValue > float64(totalMB)+0.5 {
		return 0, fmt.Errorf("the requested keep size is larger than C:")
	}
	targetMB := int64(math.Round(mbValue)) // nearest whole MB; midpoint rounds away from zero in Go.
	if targetMB <= 0 {
		return 0, fmt.Errorf("the requested size rounds to 0 MB; enter a larger value")
	}
	if targetMB >= totalMB {
		return 0, fmt.Errorf("the keep size must be smaller than the current C: size (%s MB)", commaInt(totalMB))
	}
	return targetMB, nil
}

func copyToClipboard(text string) error {
	wide := utf16.Encode([]rune(text))
	wide = append(wide, 0)
	byteCount := uintptr(len(wide) * 2)

	var opened bool
	for attempt := 0; attempt < 8; attempt++ {
		r, _, _ := openClipboard.Call(0)
		if r != 0 {
			opened = true
			break
		}
		time.Sleep(40 * time.Millisecond)
	}
	if !opened {
		return fmt.Errorf("Windows clipboard is busy or unavailable")
	}
	defer closeClipboard.Call()

	if r, _, callErr := emptyClipboard.Call(); r == 0 {
		return fmt.Errorf("could not clear clipboard: %v", callErr)
	}

	hMem, _, callErr := globalAlloc.Call(gmemMoveable, byteCount)
	if hMem == 0 {
		return fmt.Errorf("could not allocate clipboard memory: %v", callErr)
	}

	locked, _, callErr := globalLock.Call(hMem)
	if locked == 0 {
		globalFree.Call(hMem)
		return fmt.Errorf("could not lock clipboard memory: %v", callErr)
	}
	copy(unsafe.Slice((*uint16)(unsafe.Pointer(locked)), len(wide)), wide)
	globalUnlock.Call(hMem)

	if r, _, callErr := setClipboardData.Call(cfUnicodeText, hMem); r == 0 {
		globalFree.Call(hMem)
		return fmt.Errorf("could not set clipboard text: %v", callErr)
	}
	// Windows owns hMem after SetClipboardData succeeds; do not free it.
	return nil
}

func formatGB(value float64) string {
	return strconv.FormatFloat(value, 'f', 2, 64)
}

func commaInt(value int64) string {
	s := strconv.FormatInt(value, 10)
	if len(s) <= 3 {
		return s
	}
	start := len(s) % 3
	if start == 0 {
		start = 3
	}
	var b strings.Builder
	b.WriteString(s[:start])
	for i := start; i < len(s); i += 3 {
		b.WriteByte(',')
		b.WriteString(s[i : i+3])
	}
	return b.String()
}

func setColor(name string) {
	colors := map[string]int{
		"red": 12, "green": 10, "yellow": 14, "cyan": 11, "white": 15, "darkgray": 8,
	}
	if color, ok := colors[name]; ok {
		fmt.Printf("\x1b[0;%dm", color)
	}
}

func resetColor() {
	fmt.Print("\x1b[0m")
}
