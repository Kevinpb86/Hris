package handler

import (
	"errors"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
	"hris-backend/internal/model"
)

type ESSHandler struct {
	db *gorm.DB
}

func NewESSHandler(db *gorm.DB) *ESSHandler {
	return &ESSHandler{db: db}
}

// ---------- Overtime Requests ----------

func (h *ESSHandler) ListOvertimes(c *gin.Context) {
	query := h.db.Model(&model.OvertimeRequest{}).Preload("Employee").Preload("Employee.Department")
	if GetRole(c) == "employee" || c.Query("mine") == "true" {
		if empID, ok := GetEmployeeID(c); ok {
			query = query.Where("employee_id = ?", empID)
		}
	} else if empID := c.Query("employee_id"); empID != "" {
		query = query.Where("employee_id = ?", empID)
	}
	var items []model.OvertimeRequest
	if err := query.Order("submitted_at DESC").Limit(100).Find(&items).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to load overtime requests")
		return
	}

	ids := make([]uint64, len(items))
	for i := range items {
		ids[i] = items[i].ID
	}
	comments := fetchLatestApprovalComments(h.db, "overtime", ids)
	for i := range items {
		items[i].DecisionComment = comments[items[i].ID]
	}

	OK(c, "overtime requests loaded", items)
}

type createOvertimeRequest struct {
	OvertimeDate string `json:"overtime_date" binding:"required"`
	StartTime    string `json:"start_time" binding:"required"`
	EndTime      string `json:"end_time" binding:"required"`
	Reason       string `json:"reason" binding:"required,min=5"`
}

func (h *ESSHandler) CreateOvertime(c *gin.Context) {
	empID, ok := GetEmployeeID(c)
	if !ok {
		Fail(c, http.StatusBadRequest, "employee profile not linked to this account")
		return
	}

	var req createOvertimeRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		Fail(c, http.StatusBadRequest, err.Error())
		return
	}

	otDate, err := time.Parse("2006-01-02", req.OvertimeDate)
	if err != nil {
		Fail(c, http.StatusBadRequest, "overtime_date must be YYYY-MM-DD")
		return
	}
	startT, err := parseHourMinute(req.StartTime)
	if err != nil {
		Fail(c, http.StatusBadRequest, "start_time must be HH:MM")
		return
	}
	endT, err := parseHourMinute(req.EndTime)
	if err != nil {
		Fail(c, http.StatusBadRequest, "end_time must be HH:MM")
		return
	}

	durationMin := int(endT.Sub(startT).Minutes())
	if durationMin <= 0 {
		Fail(c, http.StatusBadRequest, "end_time must be after start_time")
		return
	}

	var created model.OvertimeRequest
	err = h.db.Transaction(func(tx *gorm.DB) error {
		var emp model.Employee
		if err := tx.First(&emp, empID).Error; err != nil {
			return err
		}

		status := "pending_hr"
		approverRole := "hr_admin"
		var approverID *uint64
		if emp.ManagerID != nil {
			status = "pending_manager"
			approverRole = "manager"
			approverID = emp.ManagerID
		}

		ot := model.OvertimeRequest{
			EmployeeID:        empID,
			OvertimeDate:      otDate,
			StartTime:         startT.Format("15:04:05"),
			EndTime:           endT.Format("15:04:05"),
			DurationMinutes:   durationMin,
			Reason:            req.Reason,
			Status:            status,
			CurrentApproverID: approverID,
			SubmittedAt:       time.Now(),
		}
		if err := tx.Create(&ot).Error; err != nil {
			return err
		}

		ap := model.Approval{
			EntityType:   "overtime",
			EntityID:     ot.ID,
			StepOrder:    1,
			ApproverRole: approverRole,
			ApproverID:   approverID,
			Status:       "pending",
		}
		if err := tx.Create(&ap).Error; err != nil {
			return err
		}

		created = ot
		return nil
	})
	if err != nil {
		Fail(c, http.StatusInternalServerError, "failed to submit overtime request")
		return
	}

	_ = h.db.Preload("Employee").First(&created, created.ID).Error
	Created(c, "overtime request submitted", created)
}

func (h *ESSHandler) CancelOvertime(c *gin.Context) {
	id, ok := ParseUintParam(c, "id")
	if !ok {
		return
	}
	empID, hasEmp := GetEmployeeID(c)
	role := GetRole(c)

	err := h.db.Transaction(func(tx *gorm.DB) error {
		var ot model.OvertimeRequest
		if err := tx.First(&ot, id).Error; err != nil {
			return err
		}
		if role != "hr_admin" && (!hasEmp || ot.EmployeeID != empID) {
			return errors.New("forbidden")
		}
		if ot.Status != "pending_manager" && ot.Status != "pending_hr" {
			return errors.New("only pending overtime request can be cancelled")
		}
		ot.Status = "cancelled"
		ot.CurrentApproverID = nil
		if err := tx.Save(&ot).Error; err != nil {
			return err
		}
		return tx.Where("entity_type = ? AND entity_id = ? AND status = ?", "overtime", ot.ID, "pending").
			Delete(&model.Approval{}).Error
	})
	if err != nil {
		Fail(c, http.StatusBadRequest, err.Error())
		return
	}
	OK(c, "overtime request cancelled", gin.H{"id": id, "status": "cancelled"})
}

// ---------- Attendance Correction Requests ----------

func (h *ESSHandler) ListCorrections(c *gin.Context) {
	query := h.db.Model(&model.AttendanceCorrection{}).Preload("Employee").Preload("Employee.Department")
	if GetRole(c) == "employee" || c.Query("mine") == "true" {
		if empID, ok := GetEmployeeID(c); ok {
			query = query.Where("employee_id = ?", empID)
		}
	} else if empID := c.Query("employee_id"); empID != "" {
		query = query.Where("employee_id = ?", empID)
	}
	var items []model.AttendanceCorrection
	if err := query.Order("submitted_at DESC").Limit(100).Find(&items).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to load attendance corrections")
		return
	}

	ids := make([]uint64, len(items))
	for i := range items {
		ids[i] = items[i].ID
	}
	comments := fetchLatestApprovalComments(h.db, "attendance_correction", ids)
	for i := range items {
		items[i].DecisionComment = comments[items[i].ID]
	}

	OK(c, "attendance corrections loaded", items)
}

type createCorrectionRequest struct {
	AttendanceDate    string  `json:"attendance_date" binding:"required"`
	RequestedClockIn  string  `json:"requested_clock_in" binding:"required"`
	RequestedClockOut *string `json:"requested_clock_out"`
	Reason            string  `json:"reason" binding:"required,min=5"`
}

func (h *ESSHandler) CreateCorrection(c *gin.Context) {
	empID, ok := GetEmployeeID(c)
	if !ok {
		Fail(c, http.StatusBadRequest, "employee profile not linked to this account")
		return
	}

	var req createCorrectionRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		Fail(c, http.StatusBadRequest, err.Error())
		return
	}

	attDate, err := time.Parse("2006-01-02", req.AttendanceDate)
	if err != nil {
		Fail(c, http.StatusBadRequest, "attendance_date must be YYYY-MM-DD")
		return
	}
	inTimeParsed, err := parseHourMinute(req.RequestedClockIn)
	if err != nil {
		Fail(c, http.StatusBadRequest, "requested_clock_in must be HH:MM")
		return
	}
	reqClockIn := time.Date(attDate.Year(), attDate.Month(), attDate.Day(),
		inTimeParsed.Hour(), inTimeParsed.Minute(), 0, 0, time.Local)

	var reqClockOut *time.Time
	if req.RequestedClockOut != nil && *req.RequestedClockOut != "" {
		outParsed, err := parseHourMinute(*req.RequestedClockOut)
		if err != nil {
			Fail(c, http.StatusBadRequest, "requested_clock_out must be HH:MM")
			return
		}
		t := time.Date(attDate.Year(), attDate.Month(), attDate.Day(),
			outParsed.Hour(), outParsed.Minute(), 0, 0, time.Local)
		if !t.After(reqClockIn) {
			Fail(c, http.StatusBadRequest, "requested_clock_out must be after requested_clock_in")
			return
		}
		reqClockOut = &t
	}

	var created model.AttendanceCorrection
	err = h.db.Transaction(func(tx *gorm.DB) error {
		var emp model.Employee
		if err := tx.First(&emp, empID).Error; err != nil {
			return err
		}

		status := "pending_hr"
		approverRole := "hr_admin"
		var approverID *uint64
		if emp.ManagerID != nil {
			status = "pending_manager"
			approverRole = "manager"
			approverID = emp.ManagerID
		}

		corr := model.AttendanceCorrection{
			EmployeeID:        empID,
			AttendanceDate:    attDate,
			RequestedClockIn:  reqClockIn,
			RequestedClockOut: reqClockOut,
			Reason:            req.Reason,
			Status:            status,
			CurrentApproverID: approverID,
			SubmittedAt:       time.Now(),
		}
		if err := tx.Create(&corr).Error; err != nil {
			return err
		}

		ap := model.Approval{
			EntityType:   "attendance_correction",
			EntityID:     corr.ID,
			StepOrder:    1,
			ApproverRole: approverRole,
			ApproverID:   approverID,
			Status:       "pending",
		}
		if err := tx.Create(&ap).Error; err != nil {
			return err
		}

		created = corr
		return nil
	})
	if err != nil {
		Fail(c, http.StatusInternalServerError, "failed to submit attendance correction")
		return
	}

	_ = h.db.Preload("Employee").First(&created, created.ID).Error
	Created(c, "attendance correction submitted", created)
}

func (h *ESSHandler) CancelCorrection(c *gin.Context) {
	id, ok := ParseUintParam(c, "id")
	if !ok {
		return
	}
	empID, hasEmp := GetEmployeeID(c)
	role := GetRole(c)

	err := h.db.Transaction(func(tx *gorm.DB) error {
		var ac model.AttendanceCorrection
		if err := tx.First(&ac, id).Error; err != nil {
			return err
		}
		if role != "hr_admin" && (!hasEmp || ac.EmployeeID != empID) {
			return errors.New("forbidden")
		}
		if ac.Status != "pending_manager" && ac.Status != "pending_hr" {
			return errors.New("only pending attendance correction can be cancelled")
		}
		ac.Status = "cancelled"
		ac.CurrentApproverID = nil
		if err := tx.Save(&ac).Error; err != nil {
			return err
		}
		return tx.Where("entity_type = ? AND entity_id = ? AND status = ?", "attendance_correction", ac.ID, "pending").
			Delete(&model.Approval{}).Error
	})
	if err != nil {
		Fail(c, http.StatusBadRequest, err.Error())
		return
	}
	OK(c, "attendance correction cancelled", gin.H{"id": id, "status": "cancelled"})
}

func (h *ESSHandler) GetPublicCompanyProfile(c *gin.Context) {
	var cp model.CompanyProfile
	if err := h.db.Order("id ASC").First(&cp).Error; err != nil {
		cp = model.CompanyProfile{
			CompanyName:    "PT Nusantara Digital Teknologi",
			Tagline:        "Semua urusan kerja, dalam satu genggaman.",
			Description:    "PT Nusantara Digital Teknologi adalah perusahaan solusi teknologi enterprise yang menghadirkan ekosistem kerja modern, transparan, dan terintegrasi bagi seluruh karyawan melalui Employee Self-Service.",
			Address:        "Jl. Jend. Sudirman Kav. 52-53, Jakarta Selatan",
			WorkHoursLabel: "08-17",
		}
	}

	var deptCount int64
	_ = h.db.Model(&model.Department{}).Count(&deptCount).Error

	var office model.OfficeLocation
	officeName := "Kantor Pusat Jakarta"
	radiusMeters := 200
	if err := h.db.Where("is_active = ?", true).Order("id ASC").First(&office).Error; err == nil {
		officeName = office.Name
		radiusMeters = office.RadiusMeters
		if office.Address != nil && *office.Address != "" {
			cp.Address = *office.Address
		}
	}

	var shift model.Shift
	var shiftPtr *model.Shift
	if err := h.db.Where("is_default = ?", true).First(&shift).Error; err == nil {
		shiftPtr = &shift
	} else if err := h.db.Order("id ASC").First(&shift).Error; err == nil {
		shiftPtr = &shift
	}

	OK(c, "public company profile loaded", gin.H{
		"company_name":           cp.CompanyName,
		"tagline":                cp.Tagline,
		"description":            cp.Description,
		"address":                cp.Address,
		"work_hours_label":       cp.WorkHoursLabel,
		"department_count":       deptCount,
		"office_name":            officeName,
		"geofence_radius_meters": radiusMeters,
		"default_shift":          shiftPtr,
	})
}

// ---------- Announcements & Holidays ----------

func (h *ESSHandler) ListAnnouncements(c *gin.Context) {
	var items []model.Announcement
	if err := h.db.Order("is_pinned DESC, published_at DESC").Limit(50).Find(&items).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to load announcements")
		return
	}
	OK(c, "announcements loaded", items)
}

type createAnnouncementRequest struct {
	Title    string `json:"title" binding:"required,min=3"`
	Content  string `json:"content" binding:"required,min=5"`
	Category string `json:"category" binding:"omitempty,oneof=general policy holiday payroll"`
	IsPinned bool   `json:"is_pinned"`
}

func (h *ESSHandler) CreateAnnouncement(c *gin.Context) {
	var req createAnnouncementRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		Fail(c, http.StatusBadRequest, err.Error())
		return
	}
	cat := req.Category
	if cat == "" {
		cat = "general"
	}
	userID, _ := GetUserID(c)
	ann := model.Announcement{
		Title:       req.Title,
		Content:     req.Content,
		Category:    cat,
		IsPinned:    req.IsPinned,
		PublishedAt: time.Now(),
		CreatedBy:   &userID,
	}
	if err := h.db.Create(&ann).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to create announcement")
		return
	}
	notifyAllActiveUsers(h.db, "Pengumuman Baru: "+ann.Title, ann.Content, "announcement", "announcement", ann.ID)
	Created(c, "announcement published", ann)
}

func (h *ESSHandler) DeleteAnnouncement(c *gin.Context) {
	id, ok := ParseUintParam(c, "id")
	if !ok {
		return
	}
	if err := h.db.Delete(&model.Announcement{}, id).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to delete announcement")
		return
	}
	OK(c, "announcement deleted", gin.H{"id": id})
}

func (h *ESSHandler) ListHolidays(c *gin.Context) {
	var items []model.Holiday
	if err := h.db.Order("holiday_date ASC").Find(&items).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to load holidays")
		return
	}
	OK(c, "holidays loaded", items)
}

type createHolidayRequest struct {
	HolidayDate string `json:"holiday_date" binding:"required"`
	Name        string `json:"name" binding:"required,min=2"`
	IsNational  bool   `json:"is_national"`
}

func (h *ESSHandler) CreateHoliday(c *gin.Context) {
	var req createHolidayRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		Fail(c, http.StatusBadRequest, err.Error())
		return
	}
	d, err := time.Parse("2006-01-02", req.HolidayDate)
	if err != nil {
		Fail(c, http.StatusBadRequest, "holiday_date must be YYYY-MM-DD")
		return
	}
	hol := model.Holiday{
		HolidayDate: d,
		Name:        req.Name,
		IsNational:  req.IsNational,
	}
	if err := h.db.Create(&hol).Error; err != nil {
		Fail(c, http.StatusBadRequest, "failed to add holiday: "+err.Error())
		return
	}
	Created(c, "holiday added", hol)
}

func parseHourMinute(raw string) (time.Time, error) {
	for _, layout := range []string{"15:04:05", "15:04"} {
		if t, err := time.Parse(layout, raw); err == nil {
			return t, nil
		}
	}
	return time.Time{}, errors.New("invalid time format")
}

func fetchLatestApprovalComments(db *gorm.DB, entityType string, entityIDs []uint64) map[uint64]*string {
	out := make(map[uint64]*string)
	if len(entityIDs) == 0 {
		return out
	}
	var rows []model.Approval
	if err := db.Where("entity_type = ? AND entity_id IN ? AND comment IS NOT NULL AND comment <> ''", entityType, entityIDs).
		Order("id DESC").Find(&rows).Error; err != nil {
		return out
	}
	for _, r := range rows {
		if _, exists := out[r.EntityID]; !exists && r.Comment != nil {
			out[r.EntityID] = r.Comment
		}
	}
	return out
}

type DirectoryEntry struct {
	ID             uint64  `json:"id"`
	EmployeeCode   string  `json:"employee_code"`
	FullName       string  `json:"full_name"`
	Email          string  `json:"email"`
	Phone          *string `json:"phone,omitempty"`
	AvatarURL      *string `json:"avatar_url,omitempty"`
	DepartmentName string  `json:"department_name"`
	PositionTitle  string  `json:"position_title"`
	IsManager      bool    `json:"is_manager"`
	IsOnLeave      bool    `json:"is_on_leave"`
	LeaveUntil     *string `json:"leave_until,omitempty"`
}

func (h *ESSHandler) ListDirectory(c *gin.Context) {
	var employees []model.Employee
	if err := h.db.Preload("Department").Preload("Position").Preload("User").
		Where("employment_status <> ?", "resigned").
		Order("full_name ASC").
		Find(&employees).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to load directory")
		return
	}

	today := time.Now().Format("2006-01-02")
	var activeLeaves []model.LeaveRequest
	_ = h.db.Where("status = ? AND start_date <= ? AND end_date >= ?", "approved", today, today).
		Find(&activeLeaves).Error

	leaveByEmp := make(map[uint64]string, len(activeLeaves))
	for _, lr := range activeLeaves {
		leaveByEmp[lr.EmployeeID] = lr.EndDate.Format("2006-01-02")
	}

	out := make([]DirectoryEntry, 0, len(employees))
	for _, emp := range employees {
		dept := "-"
		if emp.Department != nil {
			dept = emp.Department.Name
		}
		pos := "-"
		if emp.Position != nil {
			pos = emp.Position.Title
		}
		isMgr := emp.User != nil && (emp.User.Role == "manager" || emp.User.Role == "hr_admin")
		endDate, onLeave := leaveByEmp[emp.ID]
		var leaveUntil *string
		if onLeave {
			leaveUntil = &endDate
		}
		out = append(out, DirectoryEntry{
			ID:             emp.ID,
			EmployeeCode:   emp.EmployeeCode,
			FullName:       emp.FullName,
			Email:          emp.Email,
			Phone:          emp.Phone,
			AvatarURL:      emp.AvatarURL,
			DepartmentName: dept,
			PositionTitle:  pos,
			IsManager:      isMgr,
			IsOnLeave:      onLeave,
			LeaveUntil:     leaveUntil,
		})
	}

	OK(c, "directory loaded", out)
}
