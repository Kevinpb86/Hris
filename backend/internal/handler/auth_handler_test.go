package handler

import (
	"net/http"
	"testing"

	"hris-backend/internal/model"
)

func strPtr(s string) *string { return &s }

func TestValidateNormalizedEmail(t *testing.T) {
	email, ok := validateNormalizedEmail("  Fajar.Nugroho@HRIS.Local ")
	if !ok || email != "fajar.nugroho@hris.local" {
		t.Fatalf("expected normalized email, got (%q, %v)", email, ok)
	}

	for _, bad := range []string{"", "not-an-email", "a@localhost", "User <a@b.com>", "a b@c.com"} {
		if _, ok := validateNormalizedEmail(bad); ok {
			t.Fatalf("expected invalid email for %q", bad)
		}
	}
}

func TestApplySelfProfileUpdates(t *testing.T) {
	emp := model.Employee{
		ID:       10,
		FullName: "Fajar Nugroho",
		Email:    "fajar@hris.local",
	}

	newEmail, changed, status, msg := applySelfProfileUpdates(&emp, updateProfileRequest{
		FullName:              strPtr("  Fajar Nugroho Pratama  "),
		Email:                 strPtr("Fajar.New@hris.local"),
		Phone:                 strPtr("081234567890"),
		AvatarURL:             strPtr("/uploads/avatar-10.png"),
		BankName:              strPtr("Mandiri"),
		BankAccountNumber:     strPtr("13200012345"),
		NPWP:                  strPtr("12.345.678.9-012.000"),
		BPJSKesehatanNo:       strPtr("000123456789"),
		BPJSKetenagakerjaanNo: strPtr("9988776655"),
	})
	if status != 0 || msg != "" {
		t.Fatalf("unexpected error (%d): %s", status, msg)
	}
	if !changed || newEmail != "fajar.new@hris.local" {
		t.Fatalf("expected email change to fajar.new@hris.local, got (%q, %v)", newEmail, changed)
	}
	if emp.FullName != "Fajar Nugroho Pratama" {
		t.Fatalf("unexpected FullName: %q", emp.FullName)
	}
	if emp.Phone == nil || *emp.Phone != "081234567890" {
		t.Fatalf("unexpected Phone: %v", emp.Phone)
	}
	if emp.AvatarURL == nil || *emp.AvatarURL != "/uploads/avatar-10.png" {
		t.Fatalf("unexpected AvatarURL: %v", emp.AvatarURL)
	}
	if emp.BankName == nil || *emp.BankName != "Mandiri" {
		t.Fatalf("unexpected BankName: %v", emp.BankName)
	}
	if emp.NPWP == nil || *emp.NPWP != "12.345.678.9-012.000" {
		t.Fatalf("unexpected NPWP: %v", emp.NPWP)
	}

	// Clearing optional fields & invalid checks
	_, _, badStatus, _ := applySelfProfileUpdates(&emp, updateProfileRequest{
		AvatarURL: strPtr("javascript:alert(1)"),
	})
	if badStatus != http.StatusBadRequest {
		t.Fatalf("expected 400 for invalid avatar_url, got %d", badStatus)
	}

	_, _, clearStatus, _ := applySelfProfileUpdates(&emp, updateProfileRequest{
		AvatarURL: strPtr(""),
		NPWP:      strPtr("   "),
	})
	if clearStatus != 0 || emp.AvatarURL != nil || emp.NPWP != nil {
		t.Fatalf("expected AvatarURL and NPWP to clear cleanly")
	}
}
