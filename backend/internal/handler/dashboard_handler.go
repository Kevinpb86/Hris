package handler

import (
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
	"hris-backend/internal/model"
)

type DashboardHandler struct {
	db *gorm.DB
}

func NewDashboardHandler(db *gorm.DB) *DashboardHandler {
	return &DashboardHandler{db: db}
}

type AttendanceTrendPoint struct {
	Date    string `json:"date"`
	Present int64  `json:"present"`
	Late    int64  `json:"late"`
	Leave   int64  `json:"leave"`
}

type DepartmentDistPoint struct {
	Department string `json:"department"`
	Count      int64  `json:"count"`
}

func (h *DashboardHandler) Summary(c *gin.Context) {
	today := time.Now().Format("2006-01-02")

	var totalEmployees int64
	h.db.Model(&model.Employee{}).Where("employment_status <> ?", "resigned").Count(&totalEmployees)

	var presentToday int64
	h.db.Model(&model.Attendance{}).
		Where("attendance_date = ? AND status IN ?", today, []string{"present", "late"}).
		Count(&presentToday)

	var lateToday int64
	h.db.Model(&model.Attendance{}).
		Where("attendance_date = ? AND status = ?", today, "late").
		Count(&lateToday)

	var onLeaveToday int64
	h.db.Model(&model.LeaveRequest{}).
		Where("status = ? AND start_date <= ? AND end_date >= ?", "approved", today, today).
		Count(&onLeaveToday)

	var pendingApprovals int64
	h.db.Model(&model.Approval{}).Where("status = ?", "pending").Count(&pendingApprovals)

	var latestPeriod model.PayrollPeriod
	var latestPayrollTotal float64
	var latestPeriodName string
	if err := h.db.Order("start_date DESC").First(&latestPeriod).Error; err == nil {
		latestPeriodName = latestPeriod.PeriodName
		h.db.Model(&model.Payroll{}).
			Where("payroll_period_id = ?", latestPeriod.ID).
			Select("COALESCE(SUM(net_salary), 0)").
			Scan(&latestPayrollTotal)
	}

	// Attendance trend for the last 10 calendar days.
	startDate := time.Now().AddDate(0, 0, -9).Format("2006-01-02")
	type rawTrend struct {
		AttDate string
		Status  string
		Cnt     int64
	}
	var rawRows []rawTrend
	h.db.Table("attendances").
		Select("DATE_FORMAT(attendance_date, '%Y-%m-%d') AS att_date, status, COUNT(*) AS cnt").
		Where("attendance_date >= ?", startDate).
		Group("att_date, status").
		Order("att_date ASC").
		Scan(&rawRows)

	trendMap := make(map[string]*AttendanceTrendPoint)
	for i := 9; i >= 0; i-- {
		d := time.Now().AddDate(0, 0, -i)
		key := d.Format("2006-01-02")
		trendMap[key] = &AttendanceTrendPoint{Date: d.Format("02 Jan")}
	}
	for _, r := range rawRows {
		pt, exists := trendMap[r.AttDate]
		if !exists {
			continue
		}
		switch r.Status {
		case "present":
			pt.Present = r.Cnt
		case "late":
			pt.Late = r.Cnt
		case "leave":
			pt.Leave = r.Cnt
		}
	}
	trend := make([]AttendanceTrendPoint, 0, 10)
	for i := 9; i >= 0; i-- {
		key := time.Now().AddDate(0, 0, -i).Format("2006-01-02")
		trend = append(trend, *trendMap[key])
	}

	var deptDist []DepartmentDistPoint
	h.db.Table("employees e").
		Select("d.name AS department, COUNT(e.id) AS count").
		Joins("JOIN departments d ON d.id = e.department_id").
		Where("e.employment_status <> ?", "resigned").
		Group("d.id, d.name").
		Order("count DESC").
		Scan(&deptDist)

	var recentPendingLeaves []model.LeaveRequest
	h.db.Preload("Employee").Preload("Employee.Department").Preload("LeaveType").
		Where("status IN ?", []string{"pending_manager", "pending_hr"}).
		Order("submitted_at DESC").
		Limit(5).
		Find(&recentPendingLeaves)

	var recentAttendances []model.Attendance
	h.db.Preload("Employee").Preload("Employee.Department").Preload("Shift").
		Order("attendance_date DESC, clock_in DESC").
		Limit(6).
		Find(&recentAttendances)

	OK(c, "dashboard summary loaded", gin.H{
		"kpis": gin.H{
			"total_employees":      totalEmployees,
			"present_today":        presentToday,
			"late_today":           lateToday,
			"on_leave_today":       onLeaveToday,
			"pending_approvals":    pendingApprovals,
			"latest_payroll_total": latestPayrollTotal,
			"latest_payroll_label": latestPeriodName,
		},
		"attendance_trend":        trend,
		"department_distribution": deptDist,
		"pending_leave_requests":  recentPendingLeaves,
		"recent_attendances":      recentAttendances,
	})
}

func Health(db *gorm.DB) gin.HandlerFunc {
	return func(c *gin.Context) {
		sqlDB, err := db.DB()
		if err != nil || sqlDB.Ping() != nil {
			Fail(c, http.StatusServiceUnavailable, "database unavailable")
			return
		}
		OK(c, "hris backend healthy", gin.H{"status": "up"})
	}
}
