package handler

import (
	"net/http"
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
	Email    string `json:"email" binding:"required,email"`
	Password string `json:"password" binding:"required"`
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
	if err := h.db.Preload("Department").Preload("Position").Where("user_id = ?", user.ID).First(&emp).Error; err == nil {
		empPtr = &emp
		empIDPtr = &emp.ID
	}

	token, err := middleware.GenerateToken(h.cfg.JWTSecret, h.cfg.JWTExpiresHours, user.ID, empIDPtr, user.Email, user.Role)
	if err != nil {
		Fail(c, http.StatusInternalServerError, "failed to generate access token")
		return
	}

	now := time.Now()
	_ = h.db.Model(&user).Update("last_login_at", &now).Error

	OK(c, "login successful", gin.H{
		"token":    token,
		"user":     user,
		"employee": empPtr,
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
	})
}

type updateProfileRequest struct {
	Phone *string `json:"phone"`
}

func (h *AuthHandler) UpdateProfile(c *gin.Context) {
	empID, ok := GetEmployeeID(c)
	if !ok {
		Fail(c, http.StatusBadRequest, "employee profile not linked to this account")
		return
	}
	var req updateProfileRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		Fail(c, http.StatusBadRequest, err.Error())
		return
	}

	var emp model.Employee
	if err := h.db.First(&emp, empID).Error; err != nil {
		Fail(c, http.StatusNotFound, "employee not found")
		return
	}
	emp.Phone = req.Phone
	if err := h.db.Save(&emp).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to update profile")
		return
	}
	_ = h.db.Preload("Department").Preload("Position").Preload("Manager").First(&emp, emp.ID).Error
	OK(c, "profile updated", emp)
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
