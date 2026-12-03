package service

import (
	"bytes"
	"testing"
	"time"
)

func TestSignAndVerifyEmployeeBadge(t *testing.T) {
	secret := "super-secret-hris-key"
	now := time.Date(2026, 12, 3, 10, 0, 0, 0, time.UTC)

	tok := SignEmployeeBadge(secret, 42, "EMP-042", now)
	empID, code, ts, err := VerifyEmployeeBadge(secret, tok)
	if err != nil {
		t.Fatalf("expected valid badge token, got error: %v", err)
	}
	if empID != 42 || code != "EMP-042" || ts != now.Unix() {
		t.Fatalf("unexpected decoded badge payload: id=%d code=%s ts=%d", empID, code, ts)
	}

	if _, _, _, err := VerifyEmployeeBadge("wrong-secret", tok); err == nil {
		t.Fatalf("expected signature verification failure with wrong secret")
	}
	if _, _, _, err := VerifyEmployeeBadge(secret, "v1.42.EMP-042.123.tampered"); err == nil {
		t.Fatalf("expected tampered token to fail")
	}
}

func TestGeneratePayslipPDF(t *testing.T) {
	pdfBytes, err := GeneratePayslipPDF(PayslipPDFInput{
		CompanyName:  "PT Nusantara Digital Teknologi",
		PeriodName:   "November 2026",
		PayDate:      "25 Nov 2026",
		Status:       "paid",
		EmployeeName: "Fajar Nugroho",
		EmployeeCode: "EMP-010",
		Department:   "Engineering",
		Position:     "Backend Engineer (Go)",
		BankInfo:     "BCA 1234567890",
		NPWP:         "12.345.678.9-012.000",
		GrossSalary:  16600000,
		TotalDeduct:  990000,
		NetSalary:    15610000,
		Earnings: []PayslipPDFLines{
			{Label: "Gaji Pokok", Amount: 14500000},
			{Label: "Tunjangan Tetap", Amount: 1650000},
			{Label: "Upah Lembur", Amount: 450000},
		},
		Deductions: []PayslipPDFLines{
			{Label: "BPJS Kesehatan & TK", Amount: 410000},
			{Label: "PPh 21", Amount: 580000},
		},
	})
	if err != nil {
		t.Fatalf("failed to generate payslip pdf: %v", err)
	}
	if !bytes.HasPrefix(pdfBytes, []byte("%PDF-1.4\n")) {
		t.Fatalf("expected PDF header, got %q", pdfBytes[:16])
	}
	if !bytes.Contains(pdfBytes, []byte("Fajar Nugroho")) || !bytes.Contains(pdfBytes, []byte("Rp 15.610.000")) {
		t.Fatalf("expected employee name and net salary inside generated PDF")
	}
	if !bytes.Contains(pdfBytes, []byte("%%EOF")) {
		t.Fatalf("expected EOF marker in generated PDF")
	}
}
