package service

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"strconv"
	"strings"
	"time"
)

const badgeTokenVersion = "v1"

// SignEmployeeBadge creates an HMAC-SHA256 verifiable token for a digital employee ID badge.
func SignEmployeeBadge(secret string, employeeID uint64, employeeCode string, issuedAt time.Time) string {
	unixTs := issuedAt.UTC().Unix()
	payload := fmt.Sprintf("%s.%d.%s.%d", badgeTokenVersion, employeeID, employeeCode, unixTs)
	mac := hmac.New(sha256.New, []byte(secret))
	mac.Write([]byte(payload))
	sig := hex.EncodeToString(mac.Sum(nil))[:24]
	return fmt.Sprintf("%s.%s", payload, sig)
}

// VerifyEmployeeBadge validates a badge token signature and returns its employeeID, code, and issued timestamp.
func VerifyEmployeeBadge(secret, token string) (uint64, string, int64, error) {
	parts := strings.Split(strings.TrimSpace(token), ".")
	if len(parts) != 5 || parts[0] != badgeTokenVersion {
		return 0, "", 0, errors.New("invalid badge token format")
	}

	empID, err := strconv.ParseUint(parts[1], 10, 64)
	if err != nil || empID == 0 {
		return 0, "", 0, errors.New("invalid employee id in badge token")
	}
	code := parts[2]
	if code == "" {
		return 0, "", 0, errors.New("invalid employee code in badge token")
	}
	unixTs, err := strconv.ParseInt(parts[3], 10, 64)
	if err != nil || unixTs <= 0 {
		return 0, "", 0, errors.New("invalid timestamp in badge token")
	}

	payload := strings.Join(parts[:4], ".")
	mac := hmac.New(sha256.New, []byte(secret))
	mac.Write([]byte(payload))
	expectedSig := hex.EncodeToString(mac.Sum(nil))[:24]
	if !hmac.Equal([]byte(parts[4]), []byte(expectedSig)) {
		return 0, "", 0, errors.New("badge signature mismatch")
	}

	return empID, code, unixTs, nil
}
