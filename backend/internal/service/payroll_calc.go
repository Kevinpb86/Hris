package service

import (
	"fmt"
	"math"
	"time"
)

// RoundCurrency rounds floating-point currency values to 2 decimal places.
func RoundCurrency(value float64) float64 {
	return math.Round(value*100) / 100
}

// EvaluateAttendanceStatus determines whether a clock-in is on time or late
// relative to the shift start time ("HH:MM:SS" or "HH:MM") plus tolerance.
func EvaluateAttendanceStatus(clockIn time.Time, shiftStart string, toleranceMinutes int) (status string, lateMinutes int, err error) {
	parsed, parseErr := parseClockTime(shiftStart)
	if parseErr != nil {
		return "", 0, parseErr
	}

	shiftStartAt := time.Date(
		clockIn.Year(), clockIn.Month(), clockIn.Day(),
		parsed.Hour(), parsed.Minute(), parsed.Second(), 0,
		clockIn.Location(),
	)
	deadline := shiftStartAt.Add(time.Duration(toleranceMinutes) * time.Minute)

	if clockIn.After(deadline) {
		diff := int(clockIn.Sub(shiftStartAt).Minutes())
		if diff < 1 {
			diff = 1
		}
		return "late", diff, nil
	}
	return "present", 0, nil
}

// CalculateWorkAndOvertime computes total worked minutes and overtime minutes
// beyond the standard daily work duration (e.g., 480 minutes = 8 hours).
func CalculateWorkAndOvertime(clockIn, clockOut time.Time, standardWorkMinutes int) (workMinutes int, overtimeMinutes int) {
	if clockOut.Before(clockIn) {
		return 0, 0
	}
	total := int(clockOut.Sub(clockIn).Minutes())
	if total <= standardWorkMinutes {
		return total, 0
	}
	return total, total - standardWorkMinutes
}

func parseClockTime(raw string) (time.Time, error) {
	for _, layout := range []string{"15:04:05", "15:04"} {
		if t, err := time.Parse(layout, raw); err == nil {
			return t, nil
		}
	}
	return time.Time{}, fmt.Errorf("invalid shift time format %q", raw)
}

// PayrollCalcInput holds inputs required to compute one employee's monthly payroll.
type PayrollCalcInput struct {
	BaseSalary      float64
	FixedAllowances float64
	FixedDeductions float64
	OvertimeMinutes int
}

// PayrollCalcResult holds the computed monetary breakdown rounded to 2 decimal places.
type PayrollCalcResult struct {
	BaseSalary      float64
	TotalAllowances float64
	OvertimePay     float64
	GrossSalary     float64
	BPJSDeduction   float64
	TaxPPh21        float64
	TotalDeductions float64
	NetSalary       float64
}

const (
	// Indonesian statutory standard hourly divisor (Kepmenaker) and BPJS Kesehatan cap.
	standardMonthlyHours = 173.0
	bpjsHealthSalaryCap  = 12000000.0
	bpjsHealthEmpRate    = 0.01
	bpjsJHTEmpRate       = 0.02
)

// CalculateEmployeePayroll calculates gross salary, statutory BPJS & estimated PPh21,
// total deductions, and net take-home pay using precision rounding.
func CalculateEmployeePayroll(in PayrollCalcInput) PayrollCalcResult {
	base := RoundCurrency(math.Max(0, in.BaseSalary))
	allowances := RoundCurrency(math.Max(0, in.FixedAllowances))

	overtimeHours := float64(maxInt(0, in.OvertimeMinutes)) / 60.0
	hourlyRate := base / standardMonthlyHours
	overtimePay := RoundCurrency(hourlyRate * 1.5 * overtimeHours)

	gross := RoundCurrency(base + allowances + overtimePay)

	// BPJS Kesehatan (1% capped at Rp 12,000,000) + BPJS Ketenagakerjaan JHT (2% of base salary).
	healthBasis := math.Min(base, bpjsHealthSalaryCap)
	bpjs := RoundCurrency((healthBasis * bpjsHealthEmpRate) + (base * bpjsJHTEmpRate))

	// Simplified monthly effective PPh21 estimate above PTKP threshold (Rp 4,500,000/month).
	taxableMonthly := math.Max(0, gross-bpjs-4500000.0)
	tax := RoundCurrency(estimateMonthlyPPh21(taxableMonthly))

	otherDeductions := RoundCurrency(math.Max(0, in.FixedDeductions))
	totalDeductions := RoundCurrency(otherDeductions + bpjs + tax)
	net := RoundCurrency(math.Max(0, gross-totalDeductions))

	return PayrollCalcResult{
		BaseSalary:      base,
		TotalAllowances: allowances,
		OvertimePay:     overtimePay,
		GrossSalary:     gross,
		BPJSDeduction:   bpjs,
		TaxPPh21:        tax,
		TotalDeductions: totalDeductions,
		NetSalary:       net,
	}
}

func estimateMonthlyPPh21(taxableMonthly float64) float64 {
	if taxableMonthly <= 0 {
		return 0
	}
	if taxableMonthly <= 5000000 {
		return taxableMonthly * 0.05
	}
	if taxableMonthly <= 20000000 {
		return (5000000 * 0.05) + ((taxableMonthly - 5000000) * 0.15)
	}
	return (5000000 * 0.05) + (15000000 * 0.15) + ((taxableMonthly - 20000000) * 0.25)
}

func maxInt(a, b int) int {
	if a > b {
		return a
	}
	return b
}
