package handler

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
	"hris-backend/internal/model"
	"hris-backend/internal/service"
)

type ApprovalHandler struct {
	db *gorm.DB
}

func NewApprovalHandler(db *gorm.DB) *ApprovalHandler {
	return &ApprovalHandler{db: db}
}

type EnrichedApproval struct {
	model.Approval
	Title       string `json:"title"`
	Requester   string `json:"requester"`
	Department  string `json:"department"`
	SummaryInfo string `json:"summary_info"`
}

func (h *ApprovalHandler) List(c *gin.Context) {
	status := c.DefaultQuery("status", "pending")
	role := GetRole(c)
	empID, hasEmp := GetEmployeeID(c)

	query := h.db.Model(&model.Approval{}).Preload("Approver")
	if status != "all" && status != "" {
		query = query.Where("status = ?", status)
	}

	if role == "manager" && hasEmp {
		query = query.Where("approver_id = ? OR approver_role = ?", empID, "manager")
	}

	var approvals []model.Approval
	if err := query.Order("created_at DESC").Limit(100).Find(&approvals).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to fetch approvals")
		return
	}

	results := make([]EnrichedApproval, 0, len(approvals))
	for _, ap := range approvals {
		item := EnrichedApproval{Approval: ap}
		switch ap.EntityType {
		case "leave_request":
			var lr model.LeaveRequest
			if err := h.db.Preload("Employee").Preload("Employee.Department").Preload("LeaveType").
				First(&lr, ap.EntityID).Error; err == nil {
				if lr.LeaveType != nil {
					item.Title = lr.LeaveType.Name
				} else {
					item.Title = "Pengajuan Cuti"
				}
				if lr.Employee != nil {
					item.Requester = lr.Employee.FullName
					if lr.Employee.Department != nil {
						item.Department = lr.Employee.Department.Name
					}
				}
				item.SummaryInfo = lr.StartDate.Format("02 Jan 2006") + " - " + lr.EndDate.Format("02 Jan 2006")
			}
		case "overtime":
			var ot model.OvertimeRequest
			if err := h.db.Preload("Employee").Preload("Employee.Department").
				First(&ot, ap.EntityID).Error; err == nil {
				item.Title = fmt.Sprintf("Lembur (%d menit)", ot.DurationMinutes)
				if ot.Employee != nil {
					item.Requester = ot.Employee.FullName
					if ot.Employee.Department != nil {
						item.Department = ot.Employee.Department.Name
					}
				}
				item.SummaryInfo = ot.OvertimeDate.Format("02 Jan 2006") + " · " + ot.StartTime[:5] + " - " + ot.EndTime[:5]
			}
		case "attendance_correction":
			var ac model.AttendanceCorrection
			if err := h.db.Preload("Employee").Preload("Employee.Department").
				First(&ac, ap.EntityID).Error; err == nil {
				item.Title = "Koreksi Absensi"
				if ac.Employee != nil {
					item.Requester = ac.Employee.FullName
					if ac.Employee.Department != nil {
						item.Department = ac.Employee.Department.Name
					}
				}
				outStr := "--:--"
				if ac.RequestedClockOut != nil {
					outStr = ac.RequestedClockOut.Format("15:04")
				}
				item.SummaryInfo = ac.AttendanceDate.Format("02 Jan 2006") + " · " + ac.RequestedClockIn.Format("15:04") + " - " + outStr
			}
		case "payroll_period":
			var pp model.PayrollPeriod
			if err := h.db.First(&pp, ap.EntityID).Error; err == nil {
				item.Title = "Payroll Period: " + pp.PeriodName
				item.Requester = "HR Finance"
				item.Department = "Payroll Run"
				item.SummaryInfo = "Pay Date: " + pp.PayDate.Format("02 Jan 2006")
			}
		}
		results = append(results, item)
	}

	OK(c, "approvals loaded", results)
}

type decideApprovalRequest struct {
	Action  string  `json:"action" binding:"required,oneof=approve reject"`
	Comment *string `json:"comment"`
}

func (h *ApprovalHandler) Decide(c *gin.Context) {
	id, ok := ParseUintParam(c, "id")
	if !ok {
		return
	}

	var req decideApprovalRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		Fail(c, http.StatusBadRequest, "action must be 'approve' or 'reject'")
		return
	}

	role := GetRole(c)
	actorUserID, _ := GetUserID(c)
	actorEmpID, hasEmp := GetEmployeeID(c)

	var updatedApproval model.Approval
	err := h.db.Transaction(func(tx *gorm.DB) error {
		var ap model.Approval
		if err := tx.First(&ap, id).Error; err != nil {
			return err
		}
		if ap.Status != "pending" {
			return errors.New("approval has already been processed")
		}

		if ap.ApproverRole == "hr_admin" && role != "hr_admin" {
			return errors.New("only hr_admin can finalize this approval")
		}
		if ap.ApproverRole == "manager" && role != "hr_admin" {
			if role != "manager" || !hasEmp || (ap.ApproverID != nil && *ap.ApproverID != actorEmpID) {
				return errors.New("forbidden for this manager")
			}
		}

		now := time.Now()
		newStatus := "approved"
		if req.Action == "reject" {
			newStatus = "rejected"
		}

		ap.Status = newStatus
		ap.Comment = req.Comment
		ap.ActedAt = &now
		if ap.ApproverID == nil && hasEmp {
			ap.ApproverID = &actorEmpID
		}
		if err := tx.Save(&ap).Error; err != nil {
			return err
		}

		switch ap.EntityType {
		case "leave_request":
			if err := h.handleLeaveDecision(tx, &ap, newStatus); err != nil {
				return err
			}
		case "overtime":
			if err := h.handleOvertimeDecision(tx, &ap, newStatus); err != nil {
				return err
			}
		case "attendance_correction":
			if err := h.handleCorrectionDecision(tx, &ap, newStatus); err != nil {
				return err
			}
		case "payroll_period":
			if err := h.handlePayrollDecision(tx, &ap, newStatus); err != nil {
				return err
			}
		}

		auditBytes, _ := json.Marshal(gin.H{"action": req.Action, "comment": req.Comment, "entity_type": ap.EntityType, "entity_id": ap.EntityID})
		auditStr := string(auditBytes)
		ip := c.ClientIP()
		_ = tx.Create(&model.AuditLog{
			ActorUserID: &actorUserID,
			Action:      "APPROVAL_" + newStatus,
			EntityType:  ap.EntityType,
			EntityID:    &ap.EntityID,
			NewValues:   &auditStr,
			IPAddress:   &ip,
		}).Error

		updatedApproval = ap
		return nil
	})
	if err != nil {
		Fail(c, http.StatusBadRequest, err.Error())
		return
	}

	OK(c, "approval decision saved", updatedApproval)
}

func (h *ApprovalHandler) handleLeaveDecision(tx *gorm.DB, ap *model.Approval, newStatus string) error {
	var lr model.LeaveRequest
	if err := tx.First(&lr, ap.EntityID).Error; err != nil {
		return err
	}

	if newStatus == "rejected" {
		lr.Status = "rejected"
		lr.CurrentApproverID = nil
		if err := tx.Save(&lr).Error; err != nil {
			return err
		}
		notifyEmployeeUser(tx, lr.EmployeeID, "Pengajuan Cuti Ditolak", "Pengajuan cuti tanggal "+lr.StartDate.Format("02 Jan 2006")+" ditolak.", "approval", "leave_request", lr.ID)
		return nil
	}

	if ap.ApproverRole == "manager" && ap.StepOrder == 1 {
		lr.Status = "pending_hr"
		lr.CurrentApproverID = nil
		if err := tx.Save(&lr).Error; err != nil {
			return err
		}
		nextStep := model.Approval{
			EntityType:   "leave_request",
			EntityID:     lr.ID,
			StepOrder:    2,
			ApproverRole: "hr_admin",
			Status:       "pending",
		}
		return tx.Create(&nextStep).Error
	}

	var bal model.LeaveBalance
	if err := tx.Where("employee_id = ? AND leave_type_id = ? AND year = ?",
		lr.EmployeeID, lr.LeaveTypeID, lr.StartDate.Year()).First(&bal).Error; err == nil {
		if bal.RemainingDays < lr.TotalDays {
			return errors.New("insufficient remaining leave balance")
		}
		bal.UsedDays += lr.TotalDays
		bal.RemainingDays -= lr.TotalDays
		if err := tx.Save(&bal).Error; err != nil {
			return err
		}
	}

	lr.Status = "approved"
	lr.CurrentApproverID = nil
	if err := tx.Save(&lr).Error; err != nil {
		return err
	}
	notifyEmployeeUser(tx, lr.EmployeeID, "Pengajuan Cuti Disetujui", "Pengajuan cuti tanggal "+lr.StartDate.Format("02 Jan 2006")+" telah disetujui.", "approval", "leave_request", lr.ID)
	return nil
}

func (h *ApprovalHandler) handleOvertimeDecision(tx *gorm.DB, ap *model.Approval, newStatus string) error {
	var ot model.OvertimeRequest
	if err := tx.First(&ot, ap.EntityID).Error; err != nil {
		return err
	}

	if newStatus == "rejected" {
		ot.Status = "rejected"
		ot.CurrentApproverID = nil
		if err := tx.Save(&ot).Error; err != nil {
			return err
		}
		notifyEmployeeUser(tx, ot.EmployeeID, "Pengajuan Lembur Ditolak", "Pengajuan lembur tanggal "+ot.OvertimeDate.Format("02 Jan 2006")+" ditolak.", "approval", "overtime", ot.ID)
		return nil
	}

	if ap.ApproverRole == "manager" && ap.StepOrder == 1 {
		ot.Status = "pending_hr"
		ot.CurrentApproverID = nil
		if err := tx.Save(&ot).Error; err != nil {
			return err
		}
		return tx.Create(&model.Approval{
			EntityType:   "overtime",
			EntityID:     ot.ID,
			StepOrder:    2,
			ApproverRole: "hr_admin",
			Status:       "pending",
		}).Error
	}

	ot.Status = "approved"
	ot.CurrentApproverID = nil
	if err := tx.Save(&ot).Error; err != nil {
		return err
	}

	// Accumulate approved overtime on that day's attendance row if present.
	var att model.Attendance
	if err := tx.Where("employee_id = ? AND attendance_date = ?", ot.EmployeeID, ot.OvertimeDate.Format("2006-01-02")).First(&att).Error; err == nil {
		att.OvertimeMinutes += ot.DurationMinutes
		_ = tx.Save(&att).Error
	}
	notifyEmployeeUser(tx, ot.EmployeeID, "Pengajuan Lembur Disetujui", "Pengajuan lembur tanggal "+ot.OvertimeDate.Format("02 Jan 2006")+" telah disetujui.", "approval", "overtime", ot.ID)
	return nil
}

func (h *ApprovalHandler) handleCorrectionDecision(tx *gorm.DB, ap *model.Approval, newStatus string) error {
	var ac model.AttendanceCorrection
	if err := tx.First(&ac, ap.EntityID).Error; err != nil {
		return err
	}

	if newStatus == "rejected" {
		ac.Status = "rejected"
		ac.CurrentApproverID = nil
		if err := tx.Save(&ac).Error; err != nil {
			return err
		}
		notifyEmployeeUser(tx, ac.EmployeeID, "Koreksi Absensi Ditolak", "Pengajuan koreksi absensi tanggal "+ac.AttendanceDate.Format("02 Jan 2006")+" ditolak.", "approval", "attendance_correction", ac.ID)
		return nil
	}

	if ap.ApproverRole == "manager" && ap.StepOrder == 1 {
		ac.Status = "pending_hr"
		ac.CurrentApproverID = nil
		if err := tx.Save(&ac).Error; err != nil {
			return err
		}
		return tx.Create(&model.Approval{
			EntityType:   "attendance_correction",
			EntityID:     ac.ID,
			StepOrder:    2,
			ApproverRole: "hr_admin",
			Status:       "pending",
		}).Error
	}

	ac.Status = "approved"
	ac.CurrentApproverID = nil
	if err := tx.Save(&ac).Error; err != nil {
		return err
	}

	// Apply attendance correction to attendances table atomically.
	var shift model.Shift
	if err := tx.Where("is_default = ?", true).First(&shift).Error; err != nil {
		_ = tx.First(&shift).Error
	}

	status, _, err := service.EvaluateAttendanceStatus(ac.RequestedClockIn, shift.StartTime, shift.LateToleranceMinutes)
	if err != nil {
		status = "present"
	}

	var workMin, otMin int
	if ac.RequestedClockOut != nil {
		workMin, otMin = service.CalculateWorkAndOvertime(ac.RequestedClockIn, *ac.RequestedClockOut, 480)
	}

	dateStr := ac.AttendanceDate.Format("2006-01-02")
	var att model.Attendance
	if err := tx.Where("employee_id = ? AND attendance_date = ?", ac.EmployeeID, dateStr).First(&att).Error; err == nil {
		att.ClockIn = &ac.RequestedClockIn
		att.ClockOut = ac.RequestedClockOut
		att.Status = status
		att.WorkMinutes = workMin
		att.OvertimeMinutes = otMin
		note := "Koreksi absensi disetujui"
		att.Notes = &note
		if err := tx.Save(&att).Error; err != nil {
			return err
		}
		notifyEmployeeUser(tx, ac.EmployeeID, "Koreksi Absensi Disetujui", "Koreksi absensi tanggal "+ac.AttendanceDate.Format("02 Jan 2006")+" telah diterapkan.", "approval", "attendance_correction", ac.ID)
		return nil
	}

	note := "Koreksi absensi disetujui"
	newAtt := model.Attendance{
		EmployeeID:      ac.EmployeeID,
		ShiftID:         shift.ID,
		AttendanceDate:  ac.AttendanceDate,
		ClockIn:         &ac.RequestedClockIn,
		ClockOut:        ac.RequestedClockOut,
		Status:          status,
		WorkMinutes:     workMin,
		OvertimeMinutes: otMin,
		Notes:           &note,
	}
	if err := tx.Create(&newAtt).Error; err != nil {
		return err
	}
	notifyEmployeeUser(tx, ac.EmployeeID, "Koreksi Absensi Disetujui", "Koreksi absensi tanggal "+ac.AttendanceDate.Format("02 Jan 2006")+" telah diterapkan.", "approval", "attendance_correction", ac.ID)
	return nil
}

func (h *ApprovalHandler) handlePayrollDecision(tx *gorm.DB, ap *model.Approval, newStatus string) error {
	targetStatus := "approved"
	if newStatus == "rejected" {
		targetStatus = "draft"
	}
	if err := tx.Model(&model.PayrollPeriod{}).Where("id = ?", ap.EntityID).Update("status", targetStatus).Error; err != nil {
		return err
	}
	return tx.Model(&model.Payroll{}).Where("payroll_period_id = ?", ap.EntityID).Update("status", targetStatus).Error
}
