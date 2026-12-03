package handler

import (
	"net/http"
	"strings"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
	"hris-backend/internal/model"
)

type NotificationHandler struct {
	db *gorm.DB
}

func NewNotificationHandler(db *gorm.DB) *NotificationHandler {
	return &NotificationHandler{db: db}
}

func (h *NotificationHandler) List(c *gin.Context) {
	userID, ok := GetUserID(c)
	if !ok {
		Fail(c, http.StatusUnauthorized, "unauthorized")
		return
	}

	var items []model.Notification
	if err := h.db.Where("user_id = ?", userID).
		Order("created_at DESC, id DESC").
		Limit(50).
		Find(&items).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to load notifications")
		return
	}

	var unread int64
	_ = h.db.Model(&model.Notification{}).
		Where("user_id = ? AND is_read = ?", userID, false).
		Count(&unread).Error

	OK(c, "notifications loaded", gin.H{
		"items":        items,
		"unread_count": unread,
	})
}

func (h *NotificationHandler) MarkRead(c *gin.Context) {
	userID, ok := GetUserID(c)
	if !ok {
		Fail(c, http.StatusUnauthorized, "unauthorized")
		return
	}
	id, valid := ParseUintParam(c, "id")
	if !valid {
		return
	}
	res := h.db.Model(&model.Notification{}).
		Where("id = ? AND user_id = ?", id, userID).
		Update("is_read", true)
	if res.Error != nil {
		Fail(c, http.StatusInternalServerError, "failed to update notification")
		return
	}
	if res.RowsAffected == 0 {
		Fail(c, http.StatusNotFound, "notification not found")
		return
	}
	OK(c, "notification marked as read", gin.H{"id": id, "is_read": true})
}

func (h *NotificationHandler) MarkAllRead(c *gin.Context) {
	userID, ok := GetUserID(c)
	if !ok {
		Fail(c, http.StatusUnauthorized, "unauthorized")
		return
	}
	if err := h.db.Model(&model.Notification{}).
		Where("user_id = ? AND is_read = ?", userID, false).
		Update("is_read", true).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to mark notifications as read")
		return
	}
	OK(c, "all notifications marked as read", gin.H{"updated": true})
}

type registerDeviceTokenRequest struct {
	Platform string `json:"platform" binding:"required,oneof=android ios web"`
	Token    string `json:"token" binding:"required,min=8"`
}

func (h *NotificationHandler) RegisterDeviceToken(c *gin.Context) {
	userID, ok := GetUserID(c)
	if !ok {
		Fail(c, http.StatusUnauthorized, "unauthorized")
		return
	}
	var req registerDeviceTokenRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		Fail(c, http.StatusBadRequest, err.Error())
		return
	}

	tok := strings.TrimSpace(req.Token)
	var existing model.DeviceToken
	if err := h.db.Where("user_id = ? AND token = ?", userID, tok).First(&existing).Error; err == nil {
		existing.Platform = req.Platform
		_ = h.db.Save(&existing).Error
		OK(c, "device token updated", existing)
		return
	}

	dt := model.DeviceToken{
		UserID:   userID,
		Platform: req.Platform,
		Token:    tok,
	}
	if err := h.db.Create(&dt).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to save device token")
		return
	}
	Created(c, "device token registered", dt)
}

func notifyEmployeeUser(tx *gorm.DB, employeeID uint64, title, body, category, refType string, refID uint64) {
	var emp model.Employee
	if err := tx.Select("user_id").First(&emp, employeeID).Error; err != nil || emp.UserID == nil {
		return
	}
	n := model.Notification{
		UserID:        *emp.UserID,
		Title:         title,
		Body:          body,
		Category:      category,
		ReferenceType: &refType,
		ReferenceID:   &refID,
	}
	_ = tx.Create(&n).Error
}

func notifyAllActiveUsers(db *gorm.DB, title, body, category, refType string, refID uint64) {
	var userIDs []uint64
	if err := db.Model(&model.User{}).Where("is_active = ?", true).Pluck("id", &userIDs).Error; err != nil {
		return
	}
	if len(userIDs) == 0 {
		return
	}
	notes := make([]model.Notification, 0, len(userIDs))
	for _, uid := range userIDs {
		notes = append(notes, model.Notification{
			UserID:        uid,
			Title:         title,
			Body:          body,
			Category:      category,
			ReferenceType: &refType,
			ReferenceID:   &refID,
		})
	}
	_ = db.Create(&notes).Error
}
