// Battery Checker - native Windows CLI
// Copyright (C) 2026 Alam Ar Rafi
// Made by @Alam Ar Rafi
//
// This program queries the Windows Battery Class Driver directly. It does not
// use powercfg, PowerShell, WMI, or an HTML/XML battery report.
//
// Build target: Windows amd64 (x86-64)
// Dependencies: Go standard library only.

package main

import (
	"bufio"
	"encoding/binary"
	"flag"
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"syscall"
	"time"
	"unicode/utf16"
	"unsafe"
)

const (
	version = "1.2.0"

	fileDeviceBattery = 0x00000029
	fileReadAccess    = 0x0001
	methodBuffered    = 0x0000

	ioctlBatteryQueryTag         = (fileDeviceBattery << 16) | (fileReadAccess << 14) | (0x0010 << 2) | methodBuffered
	ioctlBatteryQueryInformation = (fileDeviceBattery << 16) | (fileReadAccess << 14) | (0x0011 << 2) | methodBuffered
	ioctlBatteryQueryStatus      = (fileDeviceBattery << 16) | (fileReadAccess << 14) | (0x0013 << 2) | methodBuffered

	genericRead       = 0x80000000
	fileShareRead     = 0x00000001
	fileShareWrite    = 0x00000002
	openExisting      = 3
	fileAttributeNorm = 0x00000080

	batteryInformationLevel  = 0
	batteryDeviceNameLevel   = 4
	batteryManufacturerLevel = 6
	batterySerialNumberLevel = 8

	batteryPowerOnLine = 0x00000001
	batteryDischarging = 0x00000002
	batteryCharging    = 0x00000004
	batteryCritical    = 0x00000008
	unknownCapacity    = 0xFFFFFFFF
)

type guid struct {
	Data1 uint32
	Data2 uint16
	Data3 uint16
	Data4 [8]byte
}

type batteryQueryInformation struct {
	BatteryTag       uint32
	InformationLevel uint32
	AtRate           int32
}

type batteryWaitStatus struct {
	BatteryTag   uint32
	Timeout      uint32
	PowerState   uint32
	LowCapacity  uint32
	HighCapacity uint32
}

type BatteryResult struct {
	DeviceName     string
	Manufacturer   string
	SerialNumber   string
	Chemistry      string
	Status         string
	VoltageMV      uint32
	DesignCapacity uint32
	FullCapacity   uint32
	CycleCount     uint32
	HealthPercent  float64
	HasHealth      bool
	HasCycleCount  bool
}

var (
	cfgmgr32 = syscall.NewLazyDLL("cfgmgr32.dll")
	kernel32 = syscall.NewLazyDLL("kernel32.dll")

	procCMGetInterfaceListSize = cfgmgr32.NewProc("CM_Get_Device_Interface_List_SizeW")
	procCMGetInterfaceList     = cfgmgr32.NewProc("CM_Get_Device_Interface_ListW")
	procCreateFile             = kernel32.NewProc("CreateFileW")
	procDeviceIoControl        = kernel32.NewProc("DeviceIoControl")
	procCloseHandle            = kernel32.NewProc("CloseHandle")

	batteryInterfaceGUID = guid{
		Data1: 0x72631e54,
		Data2: 0x78a4,
		Data3: 0x11d0,
		Data4: [8]byte{0xbc, 0xf7, 0x00, 0xaa, 0x00, 0xb7, 0xb3, 0x2a},
	}
)

var reportDirectoryOverride string

func main() {
	noPause := flag.Bool("no-pause", false, "return control to the parent launcher without waiting for Enter")
	reportDir := flag.String("report-dir", "", "directory in which to save Battery_Report.txt")
	flag.Parse()
	reportDirectoryOverride = strings.TrimSpace(*reportDir)

	printHeader()
	fmt.Println("Reading battery information from the Windows Battery Class Driver...")
	fmt.Println()

	batteries, enumErr := queryBatteries()
	if enumErr != nil || len(batteries) == 0 {
		message := "Windows reported no present battery interfaces."
		if enumErr != nil {
			message = enumErr.Error()
		}
		fmt.Println("CLASS 90 | ERROR AND DIAGNOSTICS")
		fmt.Println("90.01 Battery information could not be read from Windows.")
		fmt.Println("90.02 " + message)
		if err := writeErrorReport(message); err != nil {
			fmt.Printf("Report could not be saved: %v\n", err)
		} else {
			fmt.Printf("Report: %s\n", reportPath())
		}
		fmt.Println()
		if !*noPause {
			pause()
		}
		return
	}

	sort.SliceStable(batteries, func(i, j int) bool {
		left := strings.ToLower(batteries[i].DeviceName)
		right := strings.ToLower(batteries[j].DeviceName)
		if left == right {
			return strings.ToLower(batteries[i].SerialNumber) < strings.ToLower(batteries[j].SerialNumber)
		}
		return left < right
	})

	for i, b := range batteries {
		printBattery(i+1, b)
	}

	report := buildReport(batteries, "")
	path := reportPath()
	if err := writeReport(path, report); err != nil {
		fmt.Printf("ERROR: Could not save report: %v\n", err)
	} else {
		fmt.Printf("Report saved to: %s\n", path)
	}

	fmt.Println()
	printCredit()
	if !*noPause {
		pause()
	}
}

func printHeader() {
	fmt.Println("============================================================")
	fmt.Println("                 RAFI TECH TOOLKIT")
	fmt.Println("                  BATTERY CHECKER")
	fmt.Printf("                     Version %s\n", version)
	fmt.Println("============================================================")
	fmt.Println("CLASS 03 | BATTERY HEALTH AND CAPACITY")
	printCredit()
	fmt.Println()
}

func printCredit() {
	fmt.Println("© 2026 Alam Ar Rafi  |  Made by @Alam Ar Rafi")
}

func pause() {
	fmt.Println("Press Enter to return...")
	_, _ = bufio.NewReader(os.Stdin).ReadString('\n')
}

func queryBatteries() ([]BatteryResult, error) {
	paths, err := enumerateBatteryInterfaces()
	if err != nil {
		return nil, err
	}
	if len(paths) == 0 {
		return nil, fmt.Errorf("Windows reported no present battery interfaces.")
	}

	results := make([]BatteryResult, 0, len(paths))
	var queryErrors []string
	for _, path := range paths {
		result, err := queryOneBattery(path)
		if err != nil {
			queryErrors = append(queryErrors, err.Error())
			continue
		}
		results = append(results, result)
	}
	if len(results) == 0 {
		if len(queryErrors) > 0 {
			return nil, fmt.Errorf("could not query the battery device: %s", strings.Join(queryErrors, "; "))
		}
		return nil, fmt.Errorf("Windows reported battery interfaces, but no battery data could be read.")
	}
	return results, nil
}

func enumerateBatteryInterfaces() ([]string, error) {
	if err := procCMGetInterfaceListSize.Find(); err != nil {
		return nil, fmt.Errorf("could not load Windows Configuration Manager: %w", err)
	}
	if err := procCMGetInterfaceList.Find(); err != nil {
		return nil, fmt.Errorf("could not load battery interface enumeration: %w", err)
	}

	var charCount uint32
	ret, _, _ := procCMGetInterfaceListSize.Call(
		uintptr(unsafe.Pointer(&charCount)),
		uintptr(unsafe.Pointer(&batteryInterfaceGUID)),
		0,
		0,
	)
	if ret != 0 {
		return nil, fmt.Errorf("could not refresh battery interface list. Config Manager error: 0x%X", uint32(ret))
	}
	if charCount == 0 || charCount > 1<<20 {
		return nil, nil
	}

	buffer := make([]uint16, charCount)
	ret, _, _ = procCMGetInterfaceList.Call(
		uintptr(unsafe.Pointer(&batteryInterfaceGUID)),
		0,
		uintptr(unsafe.Pointer(&buffer[0])),
		uintptr(charCount),
		0,
	)
	if ret != 0 {
		return nil, fmt.Errorf("could not read battery interface list. Config Manager error: 0x%X", uint32(ret))
	}

	var paths []string
	start := 0
	for i, ch := range buffer {
		if ch == 0 {
			if i > start {
				paths = append(paths, syscall.UTF16ToString(buffer[start:i]))
			}
			start = i + 1
		}
	}
	return paths, nil
}

func queryOneBattery(devicePath string) (BatteryResult, error) {
	handle, err := createFile(devicePath)
	if err != nil {
		return BatteryResult{}, err
	}
	defer closeHandle(handle)

	tag, err := queryTag(handle)
	if err != nil {
		return BatteryResult{}, err
	}

	info, err := queryBatteryInfo(handle, tag)
	if err != nil {
		return BatteryResult{}, err
	}

	result := BatteryResult{
		DeviceName:     queryStringInfo(handle, tag, batteryDeviceNameLevel),
		Manufacturer:   queryStringInfo(handle, tag, batteryManufacturerLevel),
		SerialNumber:   queryStringInfo(handle, tag, batterySerialNumberLevel),
		Chemistry:      info.Chemistry,
		DesignCapacity: info.DesignCapacity,
		FullCapacity:   info.FullCapacity,
		CycleCount:     info.CycleCount,
	}
	result.Status, result.VoltageMV = queryStatus(handle, tag)
	if result.DesignCapacity != 0 && result.DesignCapacity != unknownCapacity &&
		result.FullCapacity != 0 && result.FullCapacity != unknownCapacity {
		result.HealthPercent = float64(result.FullCapacity) / float64(result.DesignCapacity) * 100
		result.HasHealth = true
	}
	result.HasCycleCount = result.CycleCount != 0 && result.CycleCount != unknownCapacity
	return result, nil
}

func createFile(devicePath string) (syscall.Handle, error) {
	pathPtr, err := syscall.UTF16PtrFromString(devicePath)
	if err != nil {
		return syscall.InvalidHandle, err
	}
	r1, _, callErr := procCreateFile.Call(
		uintptr(unsafe.Pointer(pathPtr)),
		genericRead,
		fileShareRead|fileShareWrite,
		0,
		openExisting,
		fileAttributeNorm,
		0,
	)
	handle := syscall.Handle(r1)
	if handle == syscall.InvalidHandle {
		return syscall.InvalidHandle, fmt.Errorf("could not open battery device: %v", callErr)
	}
	return handle, nil
}

func closeHandle(handle syscall.Handle) {
	if handle != 0 && handle != syscall.InvalidHandle {
		_, _, _ = procCloseHandle.Call(uintptr(handle))
	}
}

func deviceIoControl(handle syscall.Handle, code uint32, input unsafe.Pointer, inputSize uint32, output unsafe.Pointer, outputSize uint32) (uint32, error) {
	var bytesReturned uint32
	r1, _, callErr := procDeviceIoControl.Call(
		uintptr(handle),
		uintptr(code),
		uintptr(input),
		uintptr(inputSize),
		uintptr(output),
		uintptr(outputSize),
		uintptr(unsafe.Pointer(&bytesReturned)),
		0,
	)
	if r1 == 0 {
		if callErr != syscall.Errno(0) {
			return 0, callErr
		}
		return 0, fmt.Errorf("DeviceIoControl failed")
	}
	return bytesReturned, nil
}

func queryTag(handle syscall.Handle) (uint32, error) {
	timeout := uint32(10000)
	var tag uint32
	_, err := deviceIoControl(
		handle,
		ioctlBatteryQueryTag,
		unsafe.Pointer(&timeout),
		uint32(unsafe.Sizeof(timeout)),
		unsafe.Pointer(&tag),
		uint32(unsafe.Sizeof(tag)),
	)
	if err != nil {
		return 0, fmt.Errorf("could not get battery tag: %w", err)
	}
	if tag == 0 {
		return 0, fmt.Errorf("Windows returned an empty battery tag")
	}
	return tag, nil
}

type batteryInformation struct {
	Chemistry      string
	DesignCapacity uint32
	FullCapacity   uint32
	CycleCount     uint32
}

func queryBatteryInfo(handle syscall.Handle, tag uint32) (batteryInformation, error) {
	request := batteryQueryInformation{BatteryTag: tag, InformationLevel: batteryInformationLevel}
	var output [36]byte
	bytesRead, err := deviceIoControl(
		handle,
		ioctlBatteryQueryInformation,
		unsafe.Pointer(&request),
		uint32(unsafe.Sizeof(request)),
		unsafe.Pointer(&output[0]),
		uint32(len(output)),
	)
	if err != nil {
		return batteryInformation{}, fmt.Errorf("could not query battery information: %w", err)
	}
	if bytesRead < uint32(len(output)) {
		return batteryInformation{}, fmt.Errorf("battery information response was incomplete (%d of %d bytes)", bytesRead, len(output))
	}

	chemistry := strings.TrimRight(string(output[8:12]), "\x00 ")
	return batteryInformation{
		Chemistry:      chemistry,
		DesignCapacity: binary.LittleEndian.Uint32(output[12:16]),
		FullCapacity:   binary.LittleEndian.Uint32(output[16:20]),
		CycleCount:     binary.LittleEndian.Uint32(output[32:36]),
	}, nil
}

func queryStringInfo(handle syscall.Handle, tag uint32, level uint32) string {
	request := batteryQueryInformation{BatteryTag: tag, InformationLevel: level}
	buffer := make([]byte, 1024)
	bytesRead, err := deviceIoControl(
		handle,
		ioctlBatteryQueryInformation,
		unsafe.Pointer(&request),
		uint32(unsafe.Sizeof(request)),
		unsafe.Pointer(&buffer[0]),
		uint32(len(buffer)),
	)
	if err != nil || bytesRead < 2 {
		return ""
	}
	units := make([]uint16, 0, bytesRead/2)
	for i := uint32(0); i+1 < bytesRead; i += 2 {
		v := binary.LittleEndian.Uint16(buffer[i : i+2])
		if v == 0 {
			break
		}
		units = append(units, v)
	}
	return strings.TrimSpace(string(utf16.Decode(units)))
}

func queryStatus(handle syscall.Handle, tag uint32) (string, uint32) {
	request := batteryWaitStatus{BatteryTag: tag, Timeout: 0}
	var output [16]byte
	bytesRead, err := deviceIoControl(
		handle,
		ioctlBatteryQueryStatus,
		unsafe.Pointer(&request),
		uint32(unsafe.Sizeof(request)),
		unsafe.Pointer(&output[0]),
		uint32(len(output)),
	)
	if err != nil || bytesRead < 12 {
		return "Not reported", 0
	}
	powerState := binary.LittleEndian.Uint32(output[0:4])
	voltage := binary.LittleEndian.Uint32(output[8:12])
	var labels []string
	if powerState&batteryCharging != 0 {
		labels = append(labels, "Charging")
	}
	if powerState&batteryDischarging != 0 {
		labels = append(labels, "Discharging")
	}
	if powerState&batteryPowerOnLine != 0 {
		labels = append(labels, "AC connected")
	}
	if powerState&batteryCritical != 0 {
		labels = append(labels, "Critical")
	}
	if len(labels) == 0 {
		return "Not reported", voltage
	}
	return strings.Join(labels, ", "), voltage
}

func printBattery(index int, b BatteryResult) {
	sectionID := fmt.Sprintf("03.%02d", index)
	fmt.Println("------------------------------------------------------------")
	fmt.Printf("%s | BATTERY DEVICE %02d\n", sectionID, index)
	printConsoleField(sectionID+".01", "Device name", b.DeviceName)
	printConsoleField(sectionID+".02", "Manufacturer", b.Manufacturer)
	printConsoleField(sectionID+".03", "Serial number", b.SerialNumber)
	printConsoleField(sectionID+".04", "Chemistry", b.Chemistry)
	printConsoleField(sectionID+".05", "Power status", b.Status)
	if b.VoltageMV > 0 {
		printConsoleField(sectionID+".06", "Voltage", comma(uint64(b.VoltageMV))+" mV")
	} else {
		printConsoleField(sectionID+".06", "Voltage", "Not reported")
	}
	printConsoleField(sectionID+".07", "Design capacity", fmtCapacity(b.DesignCapacity))
	printConsoleField(sectionID+".08", "Full charge capacity", fmtCapacity(b.FullCapacity))
	if b.HasHealth {
		printConsoleField(sectionID+".09", "Battery health", fmt.Sprintf("%.2f%%", b.HealthPercent))
	} else {
		printConsoleField(sectionID+".09", "Battery health", "Cannot calculate")
	}
	if b.HasCycleCount {
		printConsoleField(sectionID+".10", "Cycle count", comma(uint64(b.CycleCount)))
	} else {
		printConsoleField(sectionID+".10", "Cycle count", "Not reported by battery")
	}
	fmt.Println("------------------------------------------------------------")
}

func printConsoleField(id, label, value string) {
	if strings.TrimSpace(value) == "" {
		value = "Not reported"
	}
	fmt.Printf("%-9s %-22s : %s\n", id, label, value)
}

func buildReport(batteries []BatteryResult, extra string) string {
	var out strings.Builder
	out.WriteString("============================================================\r\n")
	out.WriteString("                    LAPTOP BATTERY REPORT\r\n")
	out.WriteString("============================================================\r\n\r\n")
	out.WriteString("© 2026 Alam Ar Rafi | Made by @Alam Ar Rafi\r\n\r\n")
	computer, _ := os.Hostname()
	out.WriteString("CLASS 00 | REPORT METADATA\r\n")
	writeReportField(&out, "00.01", "Toolkit version", version)
	writeReportField(&out, "00.02", "Computer name", computer)
	writeReportField(&out, "00.03", "Report date", time.Now().Format("2006-01-02 15:04:05"))
	out.WriteString("\r\nCLASS 03 | BATTERY HEALTH AND CAPACITY\r\n")
	for i, b := range batteries {
		sectionID := fmt.Sprintf("03.%02d", i+1)
		out.WriteString(fmt.Sprintf("\r\n%s | BATTERY DEVICE %02d\r\n", sectionID, i+1))
		writeReportField(&out, sectionID+".01", "Battery device", b.DeviceName)
		writeReportField(&out, sectionID+".02", "Manufacturer", b.Manufacturer)
		writeReportField(&out, sectionID+".03", "Serial number", b.SerialNumber)
		writeReportField(&out, sectionID+".04", "Chemistry", b.Chemistry)
		writeReportField(&out, sectionID+".05", "Status", b.Status)
		if b.VoltageMV > 0 {
			writeReportField(&out, sectionID+".06", "Voltage", fmt.Sprintf("%s mV", comma(uint64(b.VoltageMV))))
		} else {
			writeReportField(&out, sectionID+".06", "Voltage", "Not reported")
		}
		writeReportField(&out, sectionID+".07", "Design capacity", fmtCapacity(b.DesignCapacity))
		writeReportField(&out, sectionID+".08", "Full charge capacity", fmtCapacity(b.FullCapacity))
		if b.HasHealth {
			writeReportField(&out, sectionID+".09", "Battery health", fmt.Sprintf("%.2f%%", b.HealthPercent))
		} else {
			writeReportField(&out, sectionID+".09", "Battery health", "Cannot calculate (relative/missing capacity data)")
		}
		if b.HasCycleCount {
			writeReportField(&out, sectionID+".10", "Cycle count", comma(uint64(b.CycleCount)))
		} else {
			writeReportField(&out, sectionID+".10", "Cycle count", "Not reported by battery")
		}
		if b.HasHealth {
			out.WriteString("\r\n" + sectionID + ".11 | HEALTH CALCULATION\r\n")
			out.WriteString(fmt.Sprintf("%s.11.01 Formula : Full charge capacity / Design capacity x 100\r\n", sectionID))
			out.WriteString(fmt.Sprintf("%s.11.02 Result  : %s / %s x 100 = %.2f%%\r\n",
				sectionID, comma(uint64(b.FullCapacity)), comma(uint64(b.DesignCapacity)), b.HealthPercent))
		}
	}
	if extra != "" {
		out.WriteString("\r\nCLASS 90 | ERROR AND DIAGNOSTICS\r\n")
		out.WriteString("90.01 " + extra + "\r\n")
	}
	out.WriteString("\r\n============================================================\r\n")
	out.WriteString("                       END OF REPORT\r\n")
	out.WriteString("============================================================\r\n")
	return out.String()
}

func writeReportField(out *strings.Builder, id, label, value string) {
	if value == "" {
		value = "Not reported"
	}
	out.WriteString(fmt.Sprintf("%-10s %-22s : %s\r\n", id, label, value))
}

func fmtCapacity(value uint32) string {
	if value == 0 || value == unknownCapacity {
		return "Not reported"
	}
	return comma(uint64(value)) + " mWh"
}

func comma(value uint64) string {
	s := fmt.Sprintf("%d", value)
	if len(s) <= 3 {
		return s
	}
	first := len(s) % 3
	if first == 0 {
		first = 3
	}
	var out strings.Builder
	out.WriteString(s[:first])
	for i := first; i < len(s); i += 3 {
		out.WriteByte(',')
		out.WriteString(s[i : i+3])
	}
	return out.String()
}

func reportPath() string {
	if reportDirectoryOverride != "" {
		return filepath.Join(reportDirectoryOverride, "Battery_Report.txt")
	}
	if envDir := strings.TrimSpace(os.Getenv("RAFI_TECH_REPORT_DIR")); envDir != "" {
		return filepath.Join(envDir, "Battery_Report.txt")
	}
	if home, err := os.UserHomeDir(); err == nil && home != "" {
		return filepath.Join(home, "Documents", "Rafi Tech Toolkit", "Battery_Report.txt")
	}
	if exe, err := os.Executable(); err == nil {
		return filepath.Join(filepath.Dir(exe), "Battery_Report.txt")
	}
	cwd, _ := os.Getwd()
	return filepath.Join(cwd, "Battery_Report.txt")
}

func writeReport(path, content string) error {
	if err := os.MkdirAll(filepath.Dir(path), 0755); err != nil {
		return fmt.Errorf("could not create report folder: %w", err)
	}
	tempPath := path + ".tmp"
	if err := os.WriteFile(tempPath, []byte(content), 0644); err != nil {
		return fmt.Errorf("could not write report: %w", err)
	}
	if err := os.Rename(tempPath, path); err != nil {
		_ = os.Remove(tempPath)
		return fmt.Errorf("could not finalize report: %w", err)
	}
	return nil
}

func writeErrorReport(message string) error {
	computer, _ := os.Hostname()
	content := "LAPTOP BATTERY REPORT\r\n\r\n" +
		"© 2026 Alam Ar Rafi | Made by @Alam Ar Rafi\r\n\r\n" +
		"CLASS 00 | REPORT METADATA\r\n" +
		fmt.Sprintf("00.01 Toolkit version : %s\r\n", version) +
		fmt.Sprintf("00.02 Computer name   : %s\r\n", computer) +
		fmt.Sprintf("00.03 Generated       : %s\r\n\r\n", time.Now().Format("2006-01-02 15:04:05")) +
		"CLASS 90 | ERROR AND DIAGNOSTICS\r\n" +
		"90.01 Battery information could not be read from Windows.\r\n" + message + "\r\n"
	return writeReport(reportPath(), content)
}
