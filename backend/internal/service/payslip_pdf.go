package service

import (
	"bytes"
	"fmt"
	"math"
	"strings"
)

type PayslipPDFLines struct {
	Label  string
	Amount float64
}

type PayslipPDFInput struct {
	CompanyName   string
	PeriodName    string
	PayDate       string
	Status        string
	EmployeeName  string
	EmployeeCode  string
	Department    string
	Position      string
	BankInfo      string
	NPWP          string
	GrossSalary   float64
	TotalDeduct   float64
	NetSalary     float64
	Earnings      []PayslipPDFLines
	Deductions    []PayslipPDFLines
}

// GeneratePayslipPDF renders a clean single-page A4 PDF 1.4 payslip document using standard Type1 fonts.
func GeneratePayslipPDF(in PayslipPDFInput) ([]byte, error) {
	if in.CompanyName == "" {
		in.CompanyName = "PT Nusantara Digital Teknologi"
	}

	var ops bytes.Buffer
	writeRect := func(x, y, w, h, r, g, b float64) {
		fmt.Fprintf(&ops, "%.3f %.3f %.3f rg\n%.1f %.1f %.1f %.1f re f\n", r, g, b, x, y, w, h)
	}
	writeLine := func(x1, y1, x2, y2, r, g, b float64) {
		fmt.Fprintf(&ops, "%.3f %.3f %.3f RG 0.8 w %.1f %.1f m %.1f %.1f l S\n", r, g, b, x1, y1, x2, y2)
	}
	writeText := func(font string, size, x, y, r, g, b float64, txt string) {
		clean := pdfEscape(txt)
		fmt.Fprintf(&ops, "BT /%s %.1f Tf %.3f %.3f %.3f rg 1 0 0 1 %.1f %.1f Tm (%s) Tj ET\n",
			font, size, r, g, b, x, y, clean)
	}

	// Header banner (Indigo/Navy)
	writeRect(40, 725, 515, 75, 0.118, 0.106, 0.294)
	writeText("F2", 16, 58, 772, 1, 1, 1, in.CompanyName)
	writeText("F1", 10, 58, 754, 0.80, 0.84, 0.96, "SLIP GAJI KARYAWAN (CONFIDENTIAL)")
	writeText("F2", 12, 390, 772, 0.431, 0.906, 0.718, in.PeriodName)
	writeText("F1", 9.5, 390, 754, 0.85, 0.88, 0.98, "Tgl Bayar: "+in.PayDate+" | "+strings.ToUpper(in.Status))

	// Employee metadata box
	writeRect(40, 622, 515, 88, 0.973, 0.980, 0.988)
	writeText("F2", 10, 56, 690, 0.059, 0.090, 0.165, "Nama: "+in.EmployeeName)
	writeText("F1", 9.5, 56, 672, 0.392, 0.455, 0.545, "NIK: "+in.EmployeeCode+"  |  Departemen: "+in.Department)
	writeText("F1", 9.5, 56, 654, 0.392, 0.455, 0.545, "Jabatan: "+in.Position)
	writeText("F1", 9.5, 56, 636, 0.392, 0.455, 0.545, "Rekening: "+in.BankInfo+"  |  NPWP: "+in.NPWP)

	y := 594.0
	// Earnings section
	writeText("F2", 11, 40, y, 0.016, 0.471, 0.341, "PENDAPATAN")
	writeText("F2", 11, 430, y, 0.016, 0.471, 0.341, formatPDFIDR(in.GrossSalary))
	y -= 8
	writeLine(40, y, 555, y, 0.655, 0.953, 0.816)
	y -= 18

	for _, item := range in.Earnings {
		if y < 180 {
			break
		}
		writeText("F1", 10, 46, y, 0.118, 0.161, 0.231, truncateASCII(item.Label, 58))
		writeText("F2", 10, 430, y, 0.016, 0.471, 0.341, "+"+formatPDFIDR(item.Amount))
		y -= 18
	}

	y -= 12
	// Deductions section
	writeText("F2", 11, 40, y, 0.745, 0.071, 0.235, "POTONGAN & PAJAK")
	writeText("F2", 11, 430, y, 0.745, 0.071, 0.235, "-"+formatPDFIDR(in.TotalDeduct))
	y -= 8
	writeLine(40, y, 555, y, 0.996, 0.804, 0.827)
	y -= 18

	for _, item := range in.Deductions {
		if y < 130 {
			break
		}
		writeText("F1", 10, 46, y, 0.118, 0.161, 0.231, truncateASCII(item.Label, 58))
		writeText("F2", 10, 430, y, 0.882, 0.114, 0.282, "-"+formatPDFIDR(item.Amount))
		y -= 18
	}

	// Summary dark card
	summaryY := math.Max(70, y-82)
	writeRect(40, summaryY, 515, 72, 0.118, 0.106, 0.294)
	writeText("F1", 10, 56, summaryY+50, 0.82, 0.85, 0.96, "Pendapatan Kotor: "+formatPDFIDR(in.GrossSalary))
	writeText("F1", 10, 320, summaryY+50, 0.992, 0.643, 0.686, "Total Potongan: -"+formatPDFIDR(in.TotalDeduct))
	writeLine(56, summaryY+36, 539, summaryY+36, 0.35, 0.38, 0.60)
	writeText("F2", 12, 56, summaryY+14, 1, 1, 1, "TAKE HOME PAY (GAJI BERSIH)")
	writeText("F2", 14, 390, summaryY+14, 0.431, 0.906, 0.718, formatPDFIDR(in.NetSalary))

	writeText("F1", 8.5, 40, 36, 0.45, 0.50, 0.58, "Dokumen ini diterbitkan secara otomatis oleh sistem HRIS dan sah tanpa tanda tangan basah.")

	streamBytes := ops.Bytes()

	// Build PDF objects with exact xref offsets
	var pdf bytes.Buffer
	pdf.WriteString("%PDF-1.4\n")
	offsets := make([]int, 0, 6)

	writeObj := func(num int, body string) {
		offsets = append(offsets, pdf.Len())
		fmt.Fprintf(&pdf, "%d 0 obj\n%s\nendobj\n", num, body)
	}

	writeObj(1, "<< /Type /Catalog /Pages 2 0 R >>")
	writeObj(2, "<< /Type /Pages /Kids [3 0 R] /Count 1 >>")
	writeObj(3, "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 4 0 R /F2 5 0 R >> >> /Contents 6 0 R >>")
	writeObj(4, "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>")
	writeObj(5, "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>")

	offsets = append(offsets, pdf.Len())
	fmt.Fprintf(&pdf, "6 0 obj\n<< /Length %d >>\nstream\n", len(streamBytes))
	pdf.Write(streamBytes)
	pdf.WriteString("\nendstream\nendobj\n")

	xrefOffset := pdf.Len()
	fmt.Fprintf(&pdf, "xref\n0 %d\n", len(offsets)+1)
	pdf.WriteString("0000000000 65535 f \n")
	for _, off := range offsets {
		fmt.Fprintf(&pdf, "%010d 00000 n \n", off)
	}
	fmt.Fprintf(&pdf, "trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n", len(offsets)+1, xrefOffset)

	return pdf.Bytes(), nil
}

func pdfEscape(s string) string {
	var b strings.Builder
	for _, r := range s {
		switch {
		case r == '\\' || r == '(' || r == ')':
			b.WriteByte('\\')
			b.WriteRune(r)
		case r == '•':
			b.WriteByte('*')
		case r == '–' || r == '—' || r == '·':
			b.WriteByte('-')
		case r >= 32 && r <= 126:
			b.WriteRune(r)
		default:
			b.WriteByte(' ')
		}
	}
	return b.String()
}

func truncateASCII(s string, max int) string {
	if len(s) <= max {
		return s
	}
	return s[:max-3] + "..."
}

func formatPDFIDR(amount float64) string {
	neg := amount < 0
	n := int64(math.Round(math.Abs(amount)))
	raw := fmt.Sprintf("%d", n)
	var parts []string
	for len(raw) > 3 {
		parts = append([]string{raw[len(raw)-3:]}, parts...)
		raw = raw[:len(raw)-3]
	}
	if raw != "" {
		parts = append([]string{raw}, parts...)
	}
	res := "Rp " + strings.Join(parts, ".")
	if neg {
		return "-" + res
	}
	return res
}
