package handler

import "testing"

func TestIsAllowedMime(t *testing.T) {
	for _, okMime := range []string{"image/jpeg", "image/png", "image/webp", "application/pdf"} {
		if !isAllowedMime(okMime) {
			t.Fatalf("expected %s to be allowed", okMime)
		}
	}
	for _, badMime := range []string{"text/html", "application/x-msdownload", "application/octet-stream"} {
		if isAllowedMime(badMime) {
			t.Fatalf("expected %s to be rejected", badMime)
		}
	}
}
