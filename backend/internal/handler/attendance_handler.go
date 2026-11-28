package handler

import (
	"encoding/json"
	"errors"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
	"hris-backend/internal/model"
	"hris-backend/internal/service"
)

type AttendanceHandler struct {
	db *gorm.DB
}

func NewAttendanceHandler(db *gorm.DB) *AttendanceHandler {
	return &AttendanceHandler{db: db}
}

func (h *AttendanceHandler) List(c *gin.Context) {
	query := h.db.Model(&model.Attendance{}).
		Preload("Employee").
		Preload("Employee.Department").
		Preload("Shift").
		Preload("OfficeLocation")

	if date := c.Query("date"); date != "" {
		query = query.Where("attendance_date = ?", date)
	}
	if status := c.Query("status"); status != "" {
		query = query.Where("status = ?", status)
	}
	if empID := c.Query("employee_id"); empID != "" {
		query = query.Where("employee_id = ?", empID)
	}

	// Non-HR/manager employees can only inspect their own attendance logs unless HR/manager.
	if GetRole(c) == "employee" {
		if empID, ok := GetEmployeeID(c); ok {
			query = query.Where("employee_id = ?", empID)
		}
	}

	var items []model.Attendance
	if err := query.Order("attendance_date DESC, id DESC").Limit(100).Find(&items).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to fetch attendance records")
		return
	}
	OK(c, "attendances loaded", items)
}

func (h *AttendanceHandler) getActiveOffice() (*model.OfficeLocation, error) {
	var office model.OfficeLocation
	if err := h.db.Where("is_active = ?", true).Order("id ASC").First(&office).Error; err != nil {
		return nil, err
	}
	return &office, nil
}

func (h *AttendanceHandler) GetOfficeLocation(c *gin.Context) {
	office, err := h.getActiveOffice()
	if err != nil {
		Fail(c, http.StatusNotFound, "active office location not configured")
		return
	}
	OK(c, "office location loaded", office)
}

type updateOfficeLocationRequest struct {
	Name            string  `json:"name" binding:"required,min=2"`
	Address         *string `json:"address"`
	Latitude        float64 `json:"latitude" binding:"gte=-90,lte=90"`
	Longitude       float64 `json:"longitude" binding:"gte=-180,lte=180"`
	RadiusMeters    int     `json:"radius_meters" binding:"required,gte=20,lte=50000"`
	EnforceGeofence bool    `json:"enforce_geofence"`
}

func (h *AttendanceHandler) UpdateOfficeLocation(c *gin.Context) {
	var req updateOfficeLocationRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		Fail(c, http.StatusBadRequest, err.Error())
		return
	}

	actorID, _ := GetUserID(c)
	var office model.OfficeLocation

	err := h.db.Transaction(func(tx *gorm.DB) error {
		if err := tx.Where("is_active = ?", true).Order("id ASC").First(&office).Error; err != nil {
			office = model.OfficeLocation{IsActive: true}
		}

		office.Name = req.Name
		office.Address = req.Address
		office.Latitude = req.Latitude
		office.Longitude = req.Longitude
		office.RadiusMeters = req.RadiusMeters
		office.EnforceGeofence = req.EnforceGeofence
		office.IsActive = true

		if err := tx.Save(&office).Error; err != nil {
			return err
		}

		payload, _ := json.Marshal(office)
		payloadStr := string(payload)
		ip := c.ClientIP()
		_ = tx.Create(&model.AuditLog{
			ActorUserID: &actorID,
			Action:      "UPDATE_OFFICE_GEOFENCE",
			EntityType:  "office_location",
			EntityID:    &office.ID,
			NewValues:   &payloadStr,
			IPAddress:   &ip,
		}).Error
		return nil
	})
	if err != nil {
		Fail(c, http.StatusInternalServerError, "failed to update office geofence: "+err.Error())
		return
	}

	OK(c, "office geofence updated", office)
}

type clockInRequest struct {
	Lat      *float64 `json:"lat"`
	Lng      *float64 `json:"lng"`
	PhotoURL *string  `json:"photo_url"`
	Notes    *string  `json:"notes"`
}

func (h *AttendanceHandler) ClockIn(c *gin.Context) {
	empID, ok := GetEmployeeID(c)
	if !ok {
		Fail(c, http.StatusBadRequest, "employee profile not linked to this account")
		return
	}

	var req clockInRequest
	_ = c.ShouldBindJSON(&req)

	now := time.Now()
	todayStr := now.Format("2006-01-02")

	var existing model.Attendance
	if err := h.db.Where("employee_id = ? AND attendance_date = ?", empID, todayStr).First(&existing).Error; err == nil {
		Fail(c, http.StatusConflict, "already clocked in today")
		return
	}

	var officeIDPtr *uint64
	var distancePtr *int
	if office, err := h.getActiveOffice(); err == nil {
		officeIDPtr = &office.ID
		geoRes, geoErr := service.ValidateGeofence(req.Lat, req.Lng, service.OfficeGeofenceConfig{
			Name:            office.Name,
			Latitude:        office.Latitude,
			Longitude:       office.Longitude,
			RadiusMeters:    office.RadiusMeters,
			EnforceGeofence: office.EnforceGeofence,
		})
		if geoErr != nil {
			statusCode := http.StatusBadRequest
			if errors.Is(geoErr, service.ErrOutsideGeofence) {
				statusCode = http.StatusForbidden
			}
			c.JSON(statusCode, gin.H{
				"success": false,
				"message": geoErr.Error(),
				"data": gin.H{
					"distance_meters": geoRes.DistanceMeters,
					"radius_meters":   office.RadiusMeters,
					"office_name":     office.Name,
				},
			})
			return
		}
		if geoRes.LocationReady {
			dist := geoRes.DistanceMeters
			distancePtr = &dist
		}
	}

	var shift model.Shift
	if err := h.db.Where("is_default = ?", true).First(&shift).Error; err != nil {
		if err2 := h.db.First(&shift).Error; err2 != nil {
			Fail(c, http.StatusInternalServerError, "no work shift configured")
			return
		}
	}

	status, _, err := service.EvaluateAttendanceStatus(now, shift.StartTime, shift.LateToleranceMinutes)
	if err != nil {
		status = "present"
	}

	todayDate, _ := time.Parse("2006-01-02", todayStr)
	ip := c.ClientIP()
	att := model.Attendance{
		EmployeeID:            empID,
		ShiftID:               shift.ID,
		OfficeLocationID:      officeIDPtr,
		AttendanceDate:        todayDate,
		ClockIn:               &now,
		Status:                status,
		ClockInIP:             &ip,
		ClockInLat:            req.Lat,
		ClockInLng:            req.Lng,
		ClockInDistanceMeters: distancePtr,
		ClockInPhotoURL:       req.PhotoURL,
		Notes:                 req.Notes,
	}

	if err := h.db.Create(&att).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to record clock-in")
		return
	}
	_ = h.db.Preload("Employee").Preload("Shift").Preload("OfficeLocation").First(&att, att.ID).Error
	Created(c, "clock-in recorded", att)
}

func (h *AttendanceHandler) ClockOut(c *gin.Context) {
	empID, ok := GetEmployeeID(c)
	if !ok {
		Fail(c, http.StatusBadRequest, "employee profile not linked to this account")
		return
	}

	now := time.Now()
	todayStr := now.Format("2006-01-02")

	var att model.Attendance
	if err := h.db.Where("employee_id = ? AND attendance_date = ?", empID, todayStr).First(&att).Error; err != nil {
		Fail(c, http.StatusNotFound, "no clock-in record found for today")
		return
	}
	if att.ClockOut != nil {
		Fail(c, http.StatusConflict, "already clocked out today")
		return
	}
	if att.ClockIn == nil {
		Fail(c, http.StatusBadRequest, "clock-in time missing")
		return
	}

	workMin, overtimeMin := service.CalculateWorkAndOvertime(*att.ClockIn, now, 480)
	att.ClockOut = &now
	att.WorkMinutes = workMin
	att.OvertimeMinutes = overtimeMin

	if err := h.db.Save(&att).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to record clock-out")
		return
	}
	_ = h.db.Preload("Employee").Preload("Shift").Preload("OfficeLocation").First(&att, att.ID).Error
	OK(c, "clock-out recorded", att)
}
