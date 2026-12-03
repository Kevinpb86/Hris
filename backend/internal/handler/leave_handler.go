package handler

import (
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
	"hris-backend/internal/model"
)

type LeaveHandler struct {
	db *gorm.DB
}

func NewLeaveHandler(db *gorm.DB) *LeaveHandler {
	return &LeaveHandler{db: db}
}

func (h *LeaveHandler) ListTypes(c *gin.Context) {
	var types []model.LeaveType
	if err := h.db.Order("id ASC").Find(&types).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to load leave types")
		return
	}
	OK(c, "leave types loaded", types)
}

func (h *LeaveHandler) ListBalances(c *gin.Context) {
	year := time.Now().Year()
	query := h.db.Model(&model.LeaveBalance{}).
		Preload("LeaveType").
		Preload("Employee").
		Where("year = ?", year)

	if GetRole(c) == "employee" || c.Query("mine") == "true" {
		if empID, ok := GetEmployeeID(c); ok {
			query = query.Where("employee_id = ?", empID)
		}
	} else if empID := c.Query("employee_id"); empID != "" {
		query = query.Where("employee_id = ?", empID)
	}

	var balances []model.LeaveBalance
	if err := query.Order("employee_id ASC, leave_type_id ASC").Find(&balances).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to load leave balances")
		return
	}
	OK(c, "leave balances loaded", balances)
}

func (h *LeaveHandler) ListRequests(c *gin.Context) {
	query := h.db.Model(&model.LeaveRequest{}).
		Preload("Employee").
		Preload("Employee.Department").
		Preload("LeaveType").
		Preload("CurrentApprover")

	if status := c.Query("status"); status != "" {
		query = query.Where("status = ?", status)
	}
	if GetRole(c) == "employee" || c.Query("mine") == "true" {
		if empID, ok := GetEmployeeID(c); ok {
			query = query.Where("employee_id = ?", empID)
		}
	} else if empID := c.Query("employee_id"); empID != "" {
		query = query.Where("employee_id = ?", empID)
	}

	var requests []model.LeaveRequest
	if err := query.Order("submitted_at DESC").Limit(100).Find(&requests).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to load leave requests")
		return
	}

	ids := make([]uint64, len(requests))
	for i := range requests {
		ids[i] = requests[i].ID
	}
	comments := fetchLatestApprovalComments(h.db, "leave_request", ids)
	for i := range requests {
		requests[i].DecisionComment = comments[requests[i].ID]
	}

	OK(c, "leave requests loaded", requests)
}

type createLeaveRequest struct {
	LeaveTypeID   uint64  `json:"leave_type_id" binding:"required"`
	StartDate     string  `json:"start_date" binding:"required"`
	EndDate       string  `json:"end_date" binding:"required"`
	Reason        string  `json:"reason" binding:"required,min=5"`
	AttachmentURL *string `json:"attachment_url"`
}

func (h *LeaveHandler) CreateRequest(c *gin.Context) {
	empID, ok := GetEmployeeID(c)
	if !ok {
		Fail(c, http.StatusBadRequest, "employee profile not linked to this account")
		return
	}

	var req createLeaveRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		Fail(c, http.StatusBadRequest, err.Error())
		return
	}

	startDate, err := time.Parse("2006-01-02", req.StartDate)
	if err != nil {
		Fail(c, http.StatusBadRequest, "start_date must be YYYY-MM-DD")
		return
	}
	endDate, err := time.Parse("2006-01-02", req.EndDate)
	if err != nil {
		Fail(c, http.StatusBadRequest, "end_date must be YYYY-MM-DD")
		return
	}
	if endDate.Before(startDate) {
		Fail(c, http.StatusBadRequest, "end_date cannot be before start_date")
		return
	}

	var leaveType model.LeaveType
	if err := h.db.First(&leaveType, req.LeaveTypeID).Error; err != nil {
		Fail(c, http.StatusBadRequest, "invalid leave_type_id")
		return
	}
	if leaveType.RequiresAttachment && (req.AttachmentURL == nil || strings.TrimSpace(*req.AttachmentURL) == "") {
		Fail(c, http.StatusBadRequest, "lampiran surat dokter wajib diunggah untuk "+leaveType.Name)
		return
	}

	totalDays := endDate.Sub(startDate).Hours()/24 + 1

	var created model.LeaveRequest
	err = h.db.Transaction(func(tx *gorm.DB) error {
		var emp model.Employee
		if err := tx.First(&emp, empID).Error; err != nil {
			return err
		}

		var balance model.LeaveBalance
		if err := tx.Where("employee_id = ? AND leave_type_id = ? AND year = ?",
			empID, req.LeaveTypeID, startDate.Year()).First(&balance).Error; err == nil {
			if balance.RemainingDays < totalDays {
				return gorm.ErrInvalidData
			}
		}

		status := "pending_hr"
		approverRole := "hr_admin"
		var approverID *uint64
		if emp.ManagerID != nil {
			status = "pending_manager"
			approverRole = "manager"
			approverID = emp.ManagerID
		}

		leaveReq := model.LeaveRequest{
			EmployeeID:        empID,
			LeaveTypeID:       req.LeaveTypeID,
			StartDate:         startDate,
			EndDate:           endDate,
			TotalDays:         totalDays,
			Reason:            req.Reason,
			AttachmentURL:     req.AttachmentURL,
			Status:            status,
			CurrentApproverID: approverID,
			SubmittedAt:       time.Now(),
		}
		if err := tx.Create(&leaveReq).Error; err != nil {
			return err
		}

		approval := model.Approval{
			EntityType:   "leave_request",
			EntityID:     leaveReq.ID,
			StepOrder:    1,
			ApproverRole: approverRole,
			ApproverID:   approverID,
			Status:       "pending",
		}
		if err := tx.Create(&approval).Error; err != nil {
			return err
		}

		created = leaveReq
		return nil
	})
	if err != nil {
		if err == gorm.ErrInvalidData {
			Fail(c, http.StatusBadRequest, "insufficient leave balance for selected leave type")
			return
		}
		Fail(c, http.StatusInternalServerError, "failed to submit leave request")
		return
	}

	_ = h.db.Preload("Employee").Preload("LeaveType").First(&created, created.ID).Error
	Created(c, "leave request submitted", created)
}

func (h *LeaveHandler) CancelRequest(c *gin.Context) {
	id, ok := ParseUintParam(c, "id")
	if !ok {
		return
	}

	empID, hasEmp := GetEmployeeID(c)
	role := GetRole(c)
	actorUserID, _ := GetUserID(c)

	err := h.db.Transaction(func(tx *gorm.DB) error {
		var lr model.LeaveRequest
		if err := tx.First(&lr, id).Error; err != nil {
			return err
		}
		if role != "hr_admin" && (!hasEmp || lr.EmployeeID != empID) {
			return errors.New("forbidden: cannot cancel another employee's request")
		}
		if lr.Status != "pending_manager" && lr.Status != "pending_hr" {
			return errors.New("only pending leave requests can be cancelled")
		}

		lr.Status = "cancelled"
		lr.CurrentApproverID = nil
		if err := tx.Save(&lr).Error; err != nil {
			return err
		}

		if err := tx.Where("entity_type = ? AND entity_id = ? AND status = ?",
			"leave_request", lr.ID, "pending").Delete(&model.Approval{}).Error; err != nil {
			return err
		}

		ip := c.ClientIP()
		_ = tx.Create(&model.AuditLog{
			ActorUserID: &actorUserID,
			Action:      "CANCEL_LEAVE_REQUEST",
			EntityType:  "leave_request",
			EntityID:    &lr.ID,
			IPAddress:   &ip,
		}).Error
		return nil
	})
	if err != nil {
		Fail(c, http.StatusBadRequest, err.Error())
		return
	}

	OK(c, "leave request cancelled", gin.H{"id": id, "status": "cancelled"})
}
