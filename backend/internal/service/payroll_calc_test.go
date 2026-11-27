package service

import (
	"testing"
	"time"
)

func TestEvaluateAttendanceStatus(t *testing.T) {
	loc := time.FixedZone("WIB", 7*3600)

	onTime := time.Date(2026, 11, 27, 8, 10, 0, 0, loc)
	status, lateMin, err := EvaluateAttendanceStatus(onTime, "08:00:00", 15)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if status != "present" || lateMin != 0 {
		t.Fatalf("expected present/0, got %s/%d", status, lateMin)
	}

	late := time.Date(2026, 11, 27, 8, 25, 0, 0, loc)
	status, lateMin, err = EvaluateAttendanceStatus(late, "08:00:00", 15)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if status != "late" || lateMin != 25 {
		t.Fatalf("expected late/25, got %s/%d", status, lateMin)
	}
}

func TestCalculateWorkAndOvertime(t *testing.T) {
	loc := time.FixedZone("WIB", 7*3600)
	in := time.Date(2026, 11, 27, 8, 0, 0, 0, loc)
	out := time.Date(2026, 11, 27, 18, 30, 0, 0, loc) // 10h 30m = 630 mins

	work, ot := CalculateWorkAndOvertime(in, out, 480)
	if work != 630 || ot != 150 {
		t.Fatalf("expected work=630, ot=150, got work=%d, ot=%d", work, ot)
	}
}

func TestCalculateEmployeePayroll(t *testing.T) {
	res := CalculateEmployeePayroll(PayrollCalcInput{
		BaseSalary:      10000000,
		FixedAllowances: 1500000,
		FixedDeductions: 100000,
		OvertimeMinutes: 120, // 2 hours
	})

	if res.BPJSDeduction != 300000 { // 1% + 2% of 10M = 300,000
		t.Fatalf("expected BPJS 300000, got %.2f", res.BPJSDeduction)
	}
	if res.OvertimePay <= 0 {
		t.Fatalf("expected positive overtime pay, got %.2f", res.OvertimePay)
	}
	if res.GrossSalary != RoundCurrency(10000000+1500000+res.OvertimePay) {
		t.Fatalf("unexpected gross salary %.2f", res.GrossSalary)
	}
	if res.NetSalary != RoundCurrency(res.GrossSalary-res.TotalDeductions) {
		t.Fatalf("net salary mismatch: gross=%.2f ded=%.2f net=%.2f", res.GrossSalary, res.TotalDeductions, res.NetSalary)
	}
}
