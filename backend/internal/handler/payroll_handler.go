package handler

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
	"hris-backend/internal/model"
	"hris-backend/internal/service"
)

type PayrollHandler struct {
	db *gorm.DB
}

func NewPayrollHandler(db *gorm.DB) *PayrollHandler {
	return &PayrollHandler{db: db}
}

type PayrollPeriodSummary struct {
	model.PayrollPeriod
	EmployeeCount int64   `json:"employee_count"`
	TotalGross    float64 `json:"total_gross"`
	TotalNet      float64 `json:"total_net"`
}

func (h *PayrollHandler) ListPeriods(c *gin.Context) {
	var periods []model.PayrollPeriod
	if err := h.db.Order("start_date DESC").Find(&periods).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to load payroll periods")
		return
	}

	summaries := make([]PayrollPeriodSummary, 0, len(periods))
	for _, p := range periods {
		var agg struct {
			Cnt        int64
			TotalGross float64
			TotalNet   float64
		}
		h.db.Model(&model.Payroll{}).
			Select("COUNT(*) AS cnt, COALESCE(SUM(gross_salary), 0) AS total_gross, COALESCE(SUM(net_salary), 0) AS total_net").
			Where("payroll_period_id = ?", p.ID).
			Scan(&agg)

		summaries = append(summaries, PayrollPeriodSummary{
			PayrollPeriod: p,
			EmployeeCount: agg.Cnt,
			TotalGross:    agg.TotalGross,
			TotalNet:      agg.TotalNet,
		})
	}
	OK(c, "payroll periods loaded", summaries)
}

func (h *PayrollHandler) GetPeriodPayrolls(c *gin.Context) {
	periodID, ok := ParseUintParam(c, "id")
	if !ok {
		return
	}

	query := h.db.Model(&model.Payroll{}).
		Preload("Employee").
		Preload("Employee.Department").
		Preload("Employee.Position").
		Preload("Items").
		Where("payroll_period_id = ?", periodID)

	if GetRole(c) == "employee" {
		if empID, hasEmp := GetEmployeeID(c); hasEmp {
			query = query.Where("employee_id = ?", empID)
		}
	}

	var payrolls []model.Payroll
	if err := query.Order("id ASC").Find(&payrolls).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to load payroll rows")
		return
	}
	OK(c, "payrolls loaded", payrolls)
}

func (h *PayrollHandler) MyPayrolls(c *gin.Context) {
	empID, ok := GetEmployeeID(c)
	if !ok {
		Fail(c, http.StatusBadRequest, "employee profile not linked to this account")
		return
	}

	var payrolls []model.Payroll
	if err := h.db.Model(&model.Payroll{}).
		Preload("PayrollPeriod").
		Preload("Items").
		Where("employee_id = ? AND status IN ?", empID, []string{"approved", "paid"}).
		Order("id DESC").
		Find(&payrolls).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to load personal payslips")
		return
	}
	OK(c, "my payslips loaded", payrolls)
}

func (h *PayrollHandler) MyPayrollPDF(c *gin.Context) {
	empID, ok := GetEmployeeID(c)
	if !ok {
		Fail(c, http.StatusBadRequest, "employee profile not linked to this account")
		return
	}
	payrollID, valid := ParseUintParam(c, "id")
	if !valid {
		return
	}

	var pr model.Payroll
	if err := h.db.Preload("PayrollPeriod").
		Preload("Employee").
		Preload("Employee.Department").
		Preload("Employee.Position").
		Preload("Items").
		Where("id = ? AND employee_id = ? AND status IN ?", payrollID, empID, []string{"approved", "paid"}).
		First(&pr).Error; err != nil {
		Fail(c, http.StatusNotFound, "payslip not found")
		return
	}

	companyName := "PT Nusantara Digital Teknologi"
	var cp model.CompanyProfile
	if err := h.db.Order("id ASC").First(&cp).Error; err == nil && cp.CompanyName != "" {
		companyName = cp.CompanyName
	}

	periodName := fmt.Sprintf("Periode #%d", pr.PayrollPeriodID)
	payDate := "-"
	if pr.PayrollPeriod != nil {
		periodName = pr.PayrollPeriod.PeriodName
		payDate = pr.PayrollPeriod.PayDate.Format("02 Jan 2006")
	}

	empName := "Karyawan"
	empCode := "-"
	deptName := "-"
	posName := "-"
	bankInfo := "-"
	npwp := "-"
	if pr.Employee != nil {
		empName = pr.Employee.FullName
		empCode = pr.Employee.EmployeeCode
		if pr.Employee.Department != nil {
			deptName = pr.Employee.Department.Name
		}
		if pr.Employee.Position != nil {
			posName = pr.Employee.Position.Title
		}
		if pr.Employee.BankName != nil && *pr.Employee.BankName != "" {
			acc := ""
			if pr.Employee.BankAccountNumber != nil {
				acc = *pr.Employee.BankAccountNumber
			}
			bankInfo = strings.TrimSpace(*pr.Employee.BankName + " " + acc)
		}
		if pr.Employee.NPWP != nil && *pr.Employee.NPWP != "" {
			npwp = *pr.Employee.NPWP
		}
	}

	var earnings []service.PayslipPDFLines
	var deductions []service.PayslipPDFLines
	for _, it := range pr.Items {
		line := service.PayslipPDFLines{Label: it.ComponentName, Amount: it.Amount}
		if it.ComponentType == "deduction" {
			deductions = append(deductions, line)
		} else {
			earnings = append(earnings, line)
		}
	}
	if len(earnings) == 0 {
		earnings = append(earnings, service.PayslipPDFLines{Label: "Gaji Pokok", Amount: pr.BaseSalary})
		if pr.TotalAllowances > 0 {
			earnings = append(earnings, service.PayslipPDFLines{Label: "Total Tunjangan", Amount: pr.TotalAllowances})
		}
		if pr.OvertimePay > 0 {
			earnings = append(earnings, service.PayslipPDFLines{Label: "Upah Lembur", Amount: pr.OvertimePay})
		}
	}
	if len(deductions) == 0 {
		deductions = append(deductions,
			service.PayslipPDFLines{Label: "BPJS Kesehatan & TK", Amount: pr.BPJSDeduction},
			service.PayslipPDFLines{Label: "PPh 21", Amount: pr.TaxPPh21},
		)
	}

	pdfBytes, err := service.GeneratePayslipPDF(service.PayslipPDFInput{
		CompanyName:  companyName,
		PeriodName:   periodName,
		PayDate:      payDate,
		Status:       pr.Status,
		EmployeeName: empName,
		EmployeeCode: empCode,
		Department:   deptName,
		Position:     posName,
		BankInfo:     bankInfo,
		NPWP:         npwp,
		GrossSalary:  pr.GrossSalary,
		TotalDeduct:  pr.TotalDeductions,
		NetSalary:    pr.NetSalary,
		Earnings:     earnings,
		Deductions:   deductions,
	})
	if err != nil {
		Fail(c, http.StatusInternalServerError, "failed to generate payslip pdf")
		return
	}

	slug := strings.ToLower(strings.ReplaceAll(periodName, " ", "-"))
	c.Header("Content-Disposition", fmt.Sprintf(`inline; filename="slip-gaji-%s.pdf"`, slug))
	c.Data(http.StatusOK, "application/pdf", pdfBytes)
}

type generatePayrollRequest struct {
	PeriodCode string `json:"period_code" binding:"required"`
	PeriodName string `json:"period_name" binding:"required"`
	StartDate  string `json:"start_date" binding:"required"`
	EndDate    string `json:"end_date" binding:"required"`
	PayDate    string `json:"pay_date" binding:"required"`
}

func (h *PayrollHandler) GeneratePeriod(c *gin.Context) {
	var req generatePayrollRequest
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
	payDate, err := time.Parse("2006-01-02", req.PayDate)
	if err != nil {
		Fail(c, http.StatusBadRequest, "pay_date must be YYYY-MM-DD")
		return
	}

	actorUserID, _ := GetUserID(c)
	var period model.PayrollPeriod

	err = h.db.Transaction(func(tx *gorm.DB) error {
		period = model.PayrollPeriod{
			PeriodCode: req.PeriodCode,
			PeriodName: req.PeriodName,
			StartDate:  startDate,
			EndDate:    endDate,
			PayDate:    payDate,
			Status:     "pending_approval",
			CreatedBy:  &actorUserID,
		}
		if err := tx.Create(&period).Error; err != nil {
			return err
		}

		var components []model.SalaryComponent
		if err := tx.Where("is_fixed = ?", true).Find(&components).Error; err != nil {
			return err
		}

		var fixedAllowances, fixedDeductions float64
		for _, comp := range components {
			if comp.ComponentType == "earning" {
				fixedAllowances += comp.DefaultAmount
			} else {
				fixedDeductions += comp.DefaultAmount
			}
		}

		var employees []model.Employee
		if err := tx.Where("employment_status <> ?", "resigned").Find(&employees).Error; err != nil {
			return err
		}

		for _, emp := range employees {
			var attStats struct {
				PresentDays     int
				LateDays        int
				OvertimeMinutes int
			}
			tx.Model(&model.Attendance{}).
				Select("SUM(CASE WHEN status IN ('present','late') THEN 1 ELSE 0 END) AS present_days, SUM(CASE WHEN status = 'late' THEN 1 ELSE 0 END) AS late_days, COALESCE(SUM(overtime_minutes), 0) AS overtime_minutes").
				Where("employee_id = ? AND attendance_date BETWEEN ? AND ?", emp.ID, req.StartDate, req.EndDate).
				Scan(&attStats)

			calc := service.CalculateEmployeePayroll(service.PayrollCalcInput{
				BaseSalary:      emp.BaseSalary,
				FixedAllowances: fixedAllowances,
				FixedDeductions: fixedDeductions,
				OvertimeMinutes: attStats.OvertimeMinutes,
			})

			payroll := model.Payroll{
				PayrollPeriodID: period.ID,
				EmployeeID:      emp.ID,
				BaseSalary:      calc.BaseSalary,
				TotalAllowances: calc.TotalAllowances,
				OvertimePay:     calc.OvertimePay,
				GrossSalary:     calc.GrossSalary,
				TotalDeductions: calc.TotalDeductions,
				BPJSDeduction:   calc.BPJSDeduction,
				TaxPPh21:        calc.TaxPPh21,
				NetSalary:       calc.NetSalary,
				WorkingDays:     22,
				PresentDays:     attStats.PresentDays,
				LateDays:        attStats.LateDays,
				Status:          "pending_approval",
			}
			if err := tx.Create(&payroll).Error; err != nil {
				return err
			}

			items := []model.PayrollItem{
				{PayrollID: payroll.ID, ComponentName: "Gaji Pokok", ComponentType: "earning", Amount: calc.BaseSalary},
			}
			for _, comp := range components {
				compID := comp.ID
				items = append(items, model.PayrollItem{
					PayrollID:         payroll.ID,
					SalaryComponentID: &compID,
					ComponentName:     comp.Name,
					ComponentType:     comp.ComponentType,
					Amount:            comp.DefaultAmount,
				})
			}
			if calc.OvertimePay > 0 {
				items = append(items, model.PayrollItem{
					PayrollID:     payroll.ID,
					ComponentName: "Uang Lembur",
					ComponentType: "earning",
					Amount:        calc.OvertimePay,
				})
			}
			items = append(items,
				model.PayrollItem{PayrollID: payroll.ID, ComponentName: "BPJS Kesehatan & JHT (Karyawan)", ComponentType: "deduction", Amount: calc.BPJSDeduction},
				model.PayrollItem{PayrollID: payroll.ID, ComponentName: "Estimasi PPh 21", ComponentType: "deduction", Amount: calc.TaxPPh21},
			)
			if err := tx.Create(&items).Error; err != nil {
				return err
			}
		}

		ap := model.Approval{
			EntityType:   "payroll_period",
			EntityID:     period.ID,
			StepOrder:    1,
			ApproverRole: "hr_admin",
			Status:       "pending",
		}
		if err := tx.Create(&ap).Error; err != nil {
			return err
		}

		payload, _ := json.Marshal(period)
		payloadStr := string(payload)
		ip := c.ClientIP()
		_ = tx.Create(&model.AuditLog{
			ActorUserID: &actorUserID,
			Action:      "GENERATE_PAYROLL_PERIOD",
			EntityType:  "payroll_period",
			EntityID:    &period.ID,
			NewValues:   &payloadStr,
			IPAddress:   &ip,
		}).Error

		return nil
	})
	if err != nil {
		Fail(c, http.StatusBadRequest, "failed to generate payroll period: "+err.Error())
		return
	}

	Created(c, "payroll period generated", period)
}

type updatePayrollStatusRequest struct {
	Status string `json:"status" binding:"required,oneof=approved paid"`
}

func (h *PayrollHandler) UpdatePeriodStatus(c *gin.Context) {
	periodID, ok := ParseUintParam(c, "id")
	if !ok {
		return
	}

	var req updatePayrollStatusRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		Fail(c, http.StatusBadRequest, "status must be 'approved' or 'paid'")
		return
	}

	err := h.db.Transaction(func(tx *gorm.DB) error {
		var period model.PayrollPeriod
		if err := tx.First(&period, periodID).Error; err != nil {
			return err
		}
		if req.Status == "paid" && period.Status != "approved" {
			return errors.New("payroll period must be approved before marking as paid")
		}

		period.Status = req.Status
		if err := tx.Save(&period).Error; err != nil {
			return err
		}

		updates := map[string]interface{}{"status": req.Status}
		if req.Status == "paid" {
			now := time.Now()
			updates["paid_at"] = &now
		}
		if err := tx.Model(&model.Payroll{}).Where("payroll_period_id = ?", periodID).Updates(updates).Error; err != nil {
			return err
		}

		var rows []model.Payroll
		if err := tx.Select("id, employee_id").Where("payroll_period_id = ?", periodID).Find(&rows).Error; err == nil {
			title := "Slip Gaji Disetujui: " + period.PeriodName
			body := "Rincian slip gaji periode " + period.PeriodName + " telah disetujui."
			if req.Status == "paid" {
				title = "Gaji Dibayarkan: " + period.PeriodName
				body = "Slip gaji periode " + period.PeriodName + " telah ditandai dibayarkan."
			}
			for _, pr := range rows {
				notifyEmployeeUser(tx, pr.EmployeeID, title, body, "payroll", "payroll", pr.ID)
			}
		}
		return nil
	})
	if err != nil {
		Fail(c, http.StatusBadRequest, err.Error())
		return
	}

	OK(c, "payroll period status updated", gin.H{"id": periodID, "status": req.Status})
}
