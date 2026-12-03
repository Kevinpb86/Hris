package handler

import (
	"crypto/rand"
	"encoding/hex"
	"errors"
	"net/http"
	"net/mail"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"golang.org/x/crypto/bcrypt"
	"gorm.io/gorm"
	"hris-backend/internal/config"
	"hris-backend/internal/middleware"
	"hris-backend/internal/model"
)

type AuthHandler struct {
	db  *gorm.DB
	cfg *config.Config
}

func NewAuthHandler(db *gorm.DB, cfg *config.Config) *AuthHandler {
	return &AuthHandler{db: db, cfg: cfg}
}

type loginRequest struct {
	Email      string `json:"email" binding:"required,email"`
	Password   string `json:"password" binding:"required"`
	DeviceName string `json:"device_name"`
}

func (h *AuthHandler) defaultShift() *model.Shift {
	var s model.Shift
	if err := h.db.Where("is_default = ?", true).First(&s).Error; err != nil {
		if err2 := h.db.Order("id ASC").First(&s).Error; err2 != nil {
			return nil
		}
	}
	return &s
}

func (h *AuthHandler) Login(c *gin.Context) {
	var req loginRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		Fail(c, http.StatusBadRequest, "email and password are required")
		return
	}

	var user model.User
	if err := h.db.Where("email = ? AND is_active = ?", req.Email, true).First(&user).Error; err != nil {
		Fail(c, http.StatusUnauthorized, "invalid email or password")
		return
	}

	if err := bcrypt.CompareHashAndPassword([]byte(user.PasswordHash), []byte(req.Password)); err != nil {
		Fail(c, http.StatusUnauthorized, "invalid email or password")
		return
	}

	var emp model.Employee
	var empPtr *model.Employee
	var empIDPtr *uint64
	if err := h.db.Preload("Department").Preload("Position").Preload("Manager").Where("user_id = ?", user.ID).First(&emp).Error; err == nil {
		empPtr = &emp
		empIDPtr = &emp.ID
	}

	sessionID := newSessionID()
	token, err := middleware.GenerateSessionToken(
		h.cfg.JWTSecret,
		h.cfg.JWTExpiresHours,
		user.ID,
		empIDPtr,
		user.Email,
		user.Role,
		sessionID,
	)
	if err != nil {
		Fail(c, http.StatusInternalServerError, "failed to generate access token")
		return
	}

	now := time.Now()
	deviceLabel := resolveDeviceLabel(req.DeviceName, c.GetHeader("X-Device-Name"), c.GetHeader("User-Agent"))
	sess := model.UserSession{
		UserID:       user.ID,
		TokenID:      sessionID,
		DeviceName:   deviceLabel,
		IPAddress:    c.ClientIP(),
		LastActiveAt: now,
		ExpiresAt:    now.Add(time.Duration(h.cfg.JWTExpiresHours) * time.Hour),
	}
	_ = h.db.Create(&sess).Error
	_ = h.db.Model(&user).Update("last_login_at", &now).Error

	OK(c, "login successful", gin.H{
		"token":         token,
		"user":          user,
		"employee":      empPtr,
		"default_shift": h.defaultShift(),
	})
}

func (h *AuthHandler) Me(c *gin.Context) {
	userID, ok := GetUserID(c)
	if !ok {
		Fail(c, http.StatusUnauthorized, "unauthorized")
		return
	}

	var user model.User
	if err := h.db.First(&user, userID).Error; err != nil {
		Fail(c, http.StatusNotFound, "user not found")
		return
	}

	var emp model.Employee
	var empPtr *model.Employee
	var balances []model.LeaveBalance
	if err := h.db.Preload("Department").Preload("Position").Preload("Manager").Where("user_id = ?", user.ID).First(&emp).Error; err == nil {
		empPtr = &emp
		_ = h.db.Preload("LeaveType").
			Where("employee_id = ? AND year = ?", emp.ID, time.Now().Year()).
			Find(&balances).Error
	}

	OK(c, "profile loaded", gin.H{
		"user":           user,
		"employee":       empPtr,
		"leave_balances": balances,
		"default_shift":  h.defaultShift(),
	})
}

type updateProfileRequest struct {
	FullName              *string `json:"full_name"`
	Email                 *string `json:"email"`
	Phone                 *string `json:"phone"`
	AvatarURL             *string `json:"avatar_url"`
	BankName              *string `json:"bank_name"`
	BankAccountNumber     *string `json:"bank_account_number"`
	NPWP                  *string `json:"npwp"`
	BPJSKesehatanNo       *string `json:"bpjs_kesehatan_no"`
	BPJSKetenagakerjaanNo *string `json:"bpjs_ketenagakerjaan_no"`
}

type apiError struct {
	status  int
	message string
}

func (e apiError) Error() string { return e.message }

func trimOptionalPtr(raw *string) *string {
	if raw == nil {
		return nil
	}
	trimmed := strings.TrimSpace(*raw)
	if trimmed == "" {
		return nil
	}
	return &trimmed
}

func validateNormalizedEmail(raw string) (string, bool) {
	normalized := strings.ToLower(strings.TrimSpace(raw))
	if normalized == "" || strings.ContainsAny(normalized, " \t\n\r") {
		return "", false
	}
	parsed, err := mail.ParseAddress(normalized)
	if err != nil || strings.ToLower(parsed.Address) != normalized {
		return "", false
	}
	parts := strings.Split(normalized, "@")
	if len(parts) != 2 || parts[0] == "" || !strings.Contains(parts[1], ".") {
		return "", false
	}
	return normalized, true
}

func applySelfProfileUpdates(emp *model.Employee, req updateProfileRequest) (newEmail string, emailChanged bool, status int, errMsg string) {
	if req.FullName != nil {
		trimmed := strings.TrimSpace(*req.FullName)
		if len(trimmed) < 2 {
			return "", false, http.StatusBadRequest, "nama lengkap minimal 2 karakter"
		}
		emp.FullName = trimmed
	}
	if req.Email != nil {
		normalized, valid := validateNormalizedEmail(*req.Email)
		if !valid {
			return "", false, http.StatusBadRequest, "format email tidak valid"
		}
		if normalized != strings.ToLower(strings.TrimSpace(emp.Email)) {
			newEmail = normalized
			emailChanged = true
			emp.Email = normalized
		}
	}
	if req.Phone != nil {
		trimmed := strings.TrimSpace(*req.Phone)
		if trimmed != "" && len(trimmed) < 6 {
			return "", false, http.StatusBadRequest, "nomor telepon minimal 6 karakter"
		}
		emp.Phone = trimOptionalPtr(req.Phone)
	}
	if req.AvatarURL != nil {
		avatar := strings.TrimSpace(*req.AvatarURL)
		if avatar == "" {
			emp.AvatarURL = nil
		} else if strings.HasPrefix(avatar, "/uploads/") ||
			strings.HasPrefix(avatar, "http://") ||
			strings.HasPrefix(avatar, "https://") {
			emp.AvatarURL = &avatar
		} else {
			return "", false, http.StatusBadRequest, "invalid avatar_url"
		}
	}
	if req.BankName != nil {
		emp.BankName = trimOptionalPtr(req.BankName)
	}
	if req.BankAccountNumber != nil {
		emp.BankAccountNumber = trimOptionalPtr(req.BankAccountNumber)
	}
	if req.NPWP != nil {
		emp.NPWP = trimOptionalPtr(req.NPWP)
	}
	if req.BPJSKesehatanNo != nil {
		emp.BPJSKesehatanNo = trimOptionalPtr(req.BPJSKesehatanNo)
	}
	if req.BPJSKetenagakerjaanNo != nil {
		emp.BPJSKetenagakerjaanNo = trimOptionalPtr(req.BPJSKetenagakerjaanNo)
	}
	return newEmail, emailChanged, 0, ""
}

func (h *AuthHandler) UpdateProfile(c *gin.Context) {
	empID, ok := GetEmployeeID(c)
	if !ok {
		Fail(c, http.StatusBadRequest, "employee profile not linked to this account")
		return
	}
	userID, hasUser := GetUserID(c)

	var req updateProfileRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		Fail(c, http.StatusBadRequest, err.Error())
		return
	}

	var updated model.Employee
	err := h.db.Transaction(func(tx *gorm.DB) error {
		var emp model.Employee
		if err := tx.First(&emp, empID).Error; err != nil {
			if errors.Is(err, gorm.ErrRecordNotFound) {
				return apiError{status: http.StatusNotFound, message: "employee not found"}
			}
			return apiError{status: http.StatusInternalServerError, message: "failed to load profile"}
		}

		newEmail, emailChanged, status, msg := applySelfProfileUpdates(&emp, req)
		if status != 0 {
			return apiError{status: status, message: msg}
		}

		if emailChanged {
			var empDup int64
			if err := tx.Model(&model.Employee{}).
				Where("LOWER(email) = ? AND id <> ?", newEmail, emp.ID).
				Count(&empDup).Error; err != nil {
				return apiError{status: http.StatusInternalServerError, message: "failed to validate email"}
			}
			if empDup > 0 {
				return apiError{status: http.StatusConflict, message: "email sudah digunakan karyawan lain"}
			}

			var linkedUserID uint64
			if hasUser {
				linkedUserID = userID
			} else if emp.UserID != nil {
				linkedUserID = *emp.UserID
			}
			if linkedUserID > 0 {
				var userDup int64
				if err := tx.Model(&model.User{}).
					Where("LOWER(email) = ? AND id <> ?", newEmail, linkedUserID).
					Count(&userDup).Error; err != nil {
					return apiError{status: http.StatusInternalServerError, message: "failed to validate email akun"}
				}
				if userDup > 0 {
					return apiError{status: http.StatusConflict, message: "email sudah digunakan akun lain"}
				}
				if err := tx.Model(&model.User{}).
					Where("id = ?", linkedUserID).
					Update("email", newEmail).Error; err != nil {
					return apiError{status: http.StatusInternalServerError, message: "failed to update login email"}
				}
			}
		}

		if err := tx.Save(&emp).Error; err != nil {
			return apiError{status: http.StatusInternalServerError, message: "failed to update profile"}
		}

		ip := c.ClientIP()
		var actor *uint64
		if hasUser {
			actor = &userID
		}
		_ = tx.Create(&model.AuditLog{
			ActorUserID: actor,
			Action:      "UPDATE_PROFILE",
			EntityType:  "employee",
			EntityID:    &emp.ID,
			IPAddress:   &ip,
		}).Error

		updated = emp
		return nil
	})
	if err != nil {
		var appErr apiError
		if errors.As(err, &appErr) {
			Fail(c, appErr.status, appErr.message)
			return
		}
		Fail(c, http.StatusInternalServerError, "failed to update profile")
		return
	}

	_ = h.db.Preload("Department").Preload("Position").Preload("Manager").First(&updated, updated.ID).Error
	OK(c, "profile updated", updated)
}

type changePasswordRequest struct {
	CurrentPassword string `json:"current_password" binding:"required"`
	NewPassword     string `json:"new_password" binding:"required,min=8"`
}

func (h *AuthHandler) ChangePassword(c *gin.Context) {
	userID, ok := GetUserID(c)
	if !ok {
		Fail(c, http.StatusUnauthorized, "unauthorized")
		return
	}
	var req changePasswordRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		Fail(c, http.StatusBadRequest, "password baru minimal 8 karakter")
		return
	}

	var user model.User
	if err := h.db.First(&user, userID).Error; err != nil {
		Fail(c, http.StatusNotFound, "user not found")
		return
	}
	if err := bcrypt.CompareHashAndPassword([]byte(user.PasswordHash), []byte(req.CurrentPassword)); err != nil {
		Fail(c, http.StatusBadRequest, "password saat ini salah")
		return
	}

	hash, err := bcrypt.GenerateFromPassword([]byte(req.NewPassword), bcrypt.DefaultCost)
	if err != nil {
		Fail(c, http.StatusInternalServerError, "failed to hash password")
		return
	}
	if err := h.db.Model(&user).Update("password_hash", string(hash)).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to update password")
		return
	}

	ip := c.ClientIP()
	_ = h.db.Create(&model.AuditLog{
		ActorUserID: &userID,
		Action:      "CHANGE_PASSWORD",
		EntityType:  "user",
		EntityID:    &userID,
		IPAddress:   &ip,
	}).Error

	OK(c, "password changed successfully", gin.H{"updated": true})
}

type sessionView struct {
	ID           uint64    `json:"id"`
	DeviceName   string    `json:"device_name"`
	IPAddress    string    `json:"ip_address"`
	LastActiveAt time.Time `json:"last_active_at"`
	ExpiresAt    time.Time `json:"expires_at"`
	CreatedAt    time.Time `json:"created_at"`
	IsCurrent    bool      `json:"is_current"`
}

func (h *AuthHandler) ListSessions(c *gin.Context) {
	userID, ok := GetUserID(c)
	if !ok {
		Fail(c, http.StatusUnauthorized, "unauthorized")
		return
	}
	currentSID := ""
	if val, exists := c.Get(middleware.ContextSessionIDKey); exists {
		currentSID, _ = val.(string)
	}

	var rows []model.UserSession
	if err := h.db.Where("user_id = ? AND revoked_at IS NULL AND expires_at > ?", userID, time.Now()).
		Order("last_active_at DESC").
		Limit(20).
		Find(&rows).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to load active sessions")
		return
	}

	out := make([]sessionView, 0, len(rows))
	for _, r := range rows {
		out = append(out, sessionView{
			ID:           r.ID,
			DeviceName:   r.DeviceName,
			IPAddress:    r.IPAddress,
			LastActiveAt: r.LastActiveAt,
			ExpiresAt:    r.ExpiresAt,
			CreatedAt:    r.CreatedAt,
			IsCurrent:    currentSID != "" && r.TokenID == currentSID,
		})
	}
	OK(c, "active sessions loaded", out)
}

func (h *AuthHandler) Logout(c *gin.Context) {
	userID, ok := GetUserID(c)
	if !ok {
		Fail(c, http.StatusUnauthorized, "unauthorized")
		return
	}
	if sidVal, exists := c.Get(middleware.ContextSessionIDKey); exists {
		if sid, ok := sidVal.(string); ok && sid != "" {
			now := time.Now()
			_ = h.db.Model(&model.UserSession{}).
				Where("user_id = ? AND token_id = ? AND revoked_at IS NULL", userID, sid).
				Update("revoked_at", &now).Error
		}
	}
	OK(c, "logged out", gin.H{"revoked": true})
}

func (h *AuthHandler) RevokeSession(c *gin.Context) {
	userID, ok := GetUserID(c)
	if !ok {
		Fail(c, http.StatusUnauthorized, "unauthorized")
		return
	}
	sessID, valid := ParseUintParam(c, "id")
	if !valid {
		return
	}
	now := time.Now()
	res := h.db.Model(&model.UserSession{}).
		Where("id = ? AND user_id = ? AND revoked_at IS NULL", sessID, userID).
		Update("revoked_at", &now)
	if res.Error != nil {
		Fail(c, http.StatusInternalServerError, "failed to revoke session")
		return
	}
	if res.RowsAffected == 0 {
		Fail(c, http.StatusNotFound, "session not found")
		return
	}
	OK(c, "session revoked", gin.H{"id": sessID})
}

func (h *AuthHandler) LogoutAllOther(c *gin.Context) {
	userID, ok := GetUserID(c)
	if !ok {
		Fail(c, http.StatusUnauthorized, "unauthorized")
		return
	}
	now := time.Now()
	query := h.db.Model(&model.UserSession{}).
		Where("user_id = ? AND revoked_at IS NULL", userID)
	if sidVal, exists := c.Get(middleware.ContextSessionIDKey); exists {
		if sid, ok := sidVal.(string); ok && sid != "" {
			query = query.Where("token_id <> ?", sid)
		}
	}
	if err := query.Update("revoked_at", &now).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to revoke other sessions")
		return
	}
	OK(c, "other sessions revoked", gin.H{"revoked": true})
}

func newSessionID() string {
	b := make([]byte, 16)
	if _, err := rand.Read(b); err != nil {
		return hex.EncodeToString([]byte(time.Now().Format("20060102150405.000")))
	}
	return hex.EncodeToString(b)
}

func resolveDeviceLabel(reqDevice, headerDevice, userAgent string) string {
	for _, cand := range []string{reqDevice, headerDevice} {
		trimmed := strings.TrimSpace(cand)
		if trimmed != "" {
			if len(trimmed) > 120 {
				return trimmed[:120]
			}
			return trimmed
		}
	}
	ua := strings.ToLower(userAgent)
	switch {
	case strings.Contains(ua, "dart") || strings.Contains(ua, "flutter"):
		return "HRIS Mobile App"
	case strings.Contains(ua, "android"):
		return "Android Device"
	case strings.Contains(ua, "iphone") || strings.Contains(ua, "ipad"):
		return "iOS Device"
	case strings.Contains(ua, "edg"):
		return "Microsoft Edge Web"
	case strings.Contains(ua, "chrome"):
		return "Google Chrome Web"
	case strings.Contains(ua, "firefox"):
		return "Firefox Web"
	case strings.Contains(ua, "safari"):
		return "Safari Web"
	default:
		return "HRIS Client"
	}
}
