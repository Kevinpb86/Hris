package seed

import (
	"fmt"
	"time"

	"golang.org/x/crypto/bcrypt"
	"gorm.io/gorm"
	"hris-backend/internal/model"
	"hris-backend/internal/service"
)

// Run populates realistic HRIS demo data idempotently when the database has no employees yet.
func Run(db *gorm.DB) error {
	if err := db.AutoMigrate(
		&model.CompanyProfile{},
		&model.UserSession{},
		&model.Notification{},
		&model.DeviceToken{},
	); err != nil {
		return err
	}
	if err := ensureDefaultCompanyProfile(db); err != nil {
		return err
	}
	if err := ensureDefaultOfficeLocation(db); err != nil {
		return err
	}
	if err := ensureESSSeedData(db); err != nil {
		return err
	}

	var empCount int64
	if err := db.Model(&model.Employee{}).Count(&empCount).Error; err != nil {
		return err
	}
	if empCount > 0 {
		return ensureAdditionalLeaveTypesAndBalances(db)
	}

	return db.Transaction(func(tx *gorm.DB) error {
		descEng := "Software Engineering & Platform"
		descHR := "Human Resources & General Affairs"
		descFin := "Finance, Accounting & Payroll"
		descMkt := "Growth, Brand & Marketing"
		descOps := "Business Operations & Support"

		depts := []model.Department{
			{Code: "ENG", Name: "Engineering", Description: &descEng},
			{Code: "HRGA", Name: "HR & GA", Description: &descHR},
			{Code: "FIN", Name: "Finance", Description: &descFin},
			{Code: "MKT", Name: "Marketing", Description: &descMkt},
			{Code: "OPS", Name: "Operations", Description: &descOps},
		}
		if err := tx.Create(&depts).Error; err != nil {
			return err
		}

		positions := []model.Position{
			{DepartmentID: depts[1].ID, Code: "HR-MGR", Title: "HR Manager", Level: "Manager", BaseSalaryMin: 12000000, BaseSalaryMax: 18000000},
			{DepartmentID: depts[0].ID, Code: "ENG-MGR", Title: "Engineering Manager", Level: "Manager", BaseSalaryMin: 18000000, BaseSalaryMax: 28000000},
			{DepartmentID: depts[0].ID, Code: "BE-ENG", Title: "Backend Engineer (Go)", Level: "Senior", BaseSalaryMin: 12000000, BaseSalaryMax: 20000000},
			{DepartmentID: depts[0].ID, Code: "FE-ENG", Title: "Frontend Engineer (Next.js)", Level: "Mid", BaseSalaryMin: 9000000, BaseSalaryMax: 15000000},
			{DepartmentID: depts[2].ID, Code: "FIN-SPEC", Title: "Payroll & Tax Specialist", Level: "Senior", BaseSalaryMin: 9500000, BaseSalaryMax: 14500000},
			{DepartmentID: depts[3].ID, Code: "MKT-LEAD", Title: "Digital Marketing Lead", Level: "Lead", BaseSalaryMin: 10000000, BaseSalaryMax: 16000000},
			{DepartmentID: depts[4].ID, Code: "OPS-STF", Title: "Operations Coordinator", Level: "Staff", BaseSalaryMin: 6500000, BaseSalaryMax: 9500000},
		}
		if err := tx.Create(&positions).Error; err != nil {
			return err
		}

		shift := model.Shift{
			Name:                 "Regular Office (08:00 - 17:00)",
			StartTime:            "08:00:00",
			EndTime:              "17:00:00",
			LateToleranceMinutes: 15,
			IsDefault:            true,
		}
		if err := tx.Create(&shift).Error; err != nil {
			return err
		}

		leaveTypes := []model.LeaveType{
			{Code: "ANNUAL", Name: "Cuti Tahunan", DefaultDaysPerYear: 12, IsPaid: true, RequiresAttachment: false},
			{Code: "SICK", Name: "Cuti Sakit", DefaultDaysPerYear: 14, IsPaid: true, RequiresAttachment: true},
			{Code: "MARRIAGE", Name: "Cuti Menikah", DefaultDaysPerYear: 3, IsPaid: true, RequiresAttachment: false},
			{Code: "IMPORTANT", Name: "Cuti Penting", DefaultDaysPerYear: 3, IsPaid: true, RequiresAttachment: false},
		}
		if err := tx.Create(&leaveTypes).Error; err != nil {
			return err
		}

		components := []model.SalaryComponent{
			{Code: "TRN", Name: "Tunjangan Transport", ComponentType: "earning", IsTaxable: true, IsFixed: true, DefaultAmount: 750000},
			{Code: "MEAL", Name: "Tunjangan Makan", ComponentType: "earning", IsTaxable: true, IsFixed: true, DefaultAmount: 650000},
			{Code: "COMM", Name: "Tunjangan Komunikasi", ComponentType: "earning", IsTaxable: true, IsFixed: true, DefaultAmount: 250000},
		}
		if err := tx.Create(&components).Error; err != nil {
			return err
		}

		hashBytes, err := bcrypt.GenerateFromPassword([]byte("Hris12345!"), bcrypt.DefaultCost)
		if err != nil {
			return err
		}
		passwordHash := string(hashBytes)

		users := []model.User{
			{Email: "hr@hris.local", PasswordHash: passwordHash, Role: "hr_admin", IsActive: true},
			{Email: "manager@hris.local", PasswordHash: passwordHash, Role: "manager", IsActive: true},
			{Email: "employee@hris.local", PasswordHash: passwordHash, Role: "employee", IsActive: true},
			{Email: "siti.rahma@hris.local", PasswordHash: passwordHash, Role: "employee", IsActive: true},
			{Email: "budi.santoso@hris.local", PasswordHash: passwordHash, Role: "employee", IsActive: true},
			{Email: "dewi.lestari@hris.local", PasswordHash: passwordHash, Role: "employee", IsActive: true},
			{Email: "rizky.pratama@hris.local", PasswordHash: passwordHash, Role: "employee", IsActive: true},
			{Email: "nadia.putri@hris.local", PasswordHash: passwordHash, Role: "employee", IsActive: true},
		}
		if err := tx.Create(&users).Error; err != nil {
			return err
		}

		// Create Managers / HR Admin first so ManagerID references are valid.
		hrEmp := model.Employee{
			UserID: &users[0].ID, EmployeeCode: "EMP-001", FullName: "Ayu Maharani", Email: users[0].Email,
			DepartmentID: depts[1].ID, PositionID: positions[0].ID, EmploymentStatus: "permanent",
			JoinDate: time.Date(2023, 2, 1, 0, 0, 0, 0, time.Local), BaseSalary: 15000000,
		}
		engMgr := model.Employee{
			UserID: &users[1].ID, EmployeeCode: "EMP-002", FullName: "Dimas Prakoso", Email: users[1].Email,
			DepartmentID: depts[0].ID, PositionID: positions[1].ID, EmploymentStatus: "permanent",
			JoinDate: time.Date(2022, 6, 15, 0, 0, 0, 0, time.Local), BaseSalary: 22000000,
		}
		if err := tx.Create(&hrEmp).Error; err != nil {
			return err
		}
		if err := tx.Create(&engMgr).Error; err != nil {
			return err
		}

		staff := []model.Employee{
			{UserID: &users[2].ID, EmployeeCode: "EMP-003", FullName: "Fajar Nugroho", Email: users[2].Email, DepartmentID: depts[0].ID, PositionID: positions[2].ID, ManagerID: &engMgr.ID, EmploymentStatus: "permanent", JoinDate: time.Date(2024, 1, 10, 0, 0, 0, 0, time.Local), BaseSalary: 14500000},
			{UserID: &users[3].ID, EmployeeCode: "EMP-004", FullName: "Siti Rahmawati", Email: users[3].Email, DepartmentID: depts[0].ID, PositionID: positions[3].ID, ManagerID: &engMgr.ID, EmploymentStatus: "permanent", JoinDate: time.Date(2024, 4, 1, 0, 0, 0, 0, time.Local), BaseSalary: 11500000},
			{UserID: &users[4].ID, EmployeeCode: "EMP-005", FullName: "Budi Santoso", Email: users[4].Email, DepartmentID: depts[2].ID, PositionID: positions[4].ID, ManagerID: &hrEmp.ID, EmploymentStatus: "permanent", JoinDate: time.Date(2023, 8, 20, 0, 0, 0, 0, time.Local), BaseSalary: 12000000},
			{UserID: &users[5].ID, EmployeeCode: "EMP-006", FullName: "Dewi Lestari", Email: users[5].Email, DepartmentID: depts[3].ID, PositionID: positions[5].ID, ManagerID: &hrEmp.ID, EmploymentStatus: "contract", JoinDate: time.Date(2025, 2, 1, 0, 0, 0, 0, time.Local), BaseSalary: 13000000},
			{UserID: &users[6].ID, EmployeeCode: "EMP-007", FullName: "Rizky Pratama", Email: users[6].Email, DepartmentID: depts[4].ID, PositionID: positions[6].ID, ManagerID: &hrEmp.ID, EmploymentStatus: "probation", JoinDate: time.Date(2026, 9, 1, 0, 0, 0, 0, time.Local), BaseSalary: 7800000},
			{UserID: &users[7].ID, EmployeeCode: "EMP-008", FullName: "Nadia Putri", Email: users[7].Email, DepartmentID: depts[0].ID, PositionID: positions[3].ID, ManagerID: &engMgr.ID, EmploymentStatus: "permanent", JoinDate: time.Date(2025, 5, 12, 0, 0, 0, 0, time.Local), BaseSalary: 11000000},
		}
		if err := tx.Create(&staff).Error; err != nil {
			return err
		}

		allEmployees := append([]model.Employee{hrEmp, engMgr}, staff...)

		// Seed leave balances for current year.
		year := uint16(time.Now().Year())
		var balances []model.LeaveBalance
		for _, emp := range allEmployees {
			for _, lt := range leaveTypes {
				balances = append(balances, model.LeaveBalance{
					EmployeeID:    emp.ID,
					LeaveTypeID:   lt.ID,
					Year:          year,
					AllocatedDays: lt.DefaultDaysPerYear,
					UsedDays:      0,
					RemainingDays: lt.DefaultDaysPerYear,
				})
			}
		}
		if err := tx.Create(&balances).Error; err != nil {
			return err
		}

		// Seed 10 days of realistic attendance records so dashboard Area Chart has real data.
		var attendances []model.Attendance
		now := time.Now()
		for dayOffset := 9; dayOffset >= 0; dayOffset-- {
			d := now.AddDate(0, 0, -dayOffset)
			attDate := time.Date(d.Year(), d.Month(), d.Day(), 0, 0, 0, 0, time.Local)
			for idx, emp := range allEmployees {
				if dayOffset == 0 && idx == len(allEmployees)-1 {
					// Leave 1 employee on leave today for variety.
					attendances = append(attendances, model.Attendance{
						EmployeeID: emp.ID, ShiftID: shift.ID, AttendanceDate: attDate, Status: "leave",
					})
					continue
				}
				inMinute := 52 + (idx*3)%15 // 07:52 - 08:06
				status := "present"
				inHour := 7
				if inMinute >= 60 {
					inHour = 8
					inMinute -= 60
				}
				if (idx+dayOffset)%6 == 0 {
					inHour = 8
					inMinute = 22
					status = "late"
				}
				clockIn := time.Date(d.Year(), d.Month(), d.Day(), inHour, inMinute, 0, 0, time.Local)
				var clockOut *time.Time
				workMin := 0
				otMin := 0
				if dayOffset > 0 {
					co := time.Date(d.Year(), d.Month(), d.Day(), 17, 15+(idx*5)%45, 0, 0, time.Local)
					clockOut = &co
					workMin, otMin = service.CalculateWorkAndOvertime(clockIn, co, 480)
				}
				ip := fmt.Sprintf("192.168.1.%d", 20+idx)
				attendances = append(attendances, model.Attendance{
					EmployeeID:      emp.ID,
					ShiftID:         shift.ID,
					AttendanceDate:  attDate,
					ClockIn:         &clockIn,
					ClockOut:        clockOut,
					Status:          status,
					WorkMinutes:     workMin,
					OvertimeMinutes: otMin,
					ClockInIP:       &ip,
				})
			}
		}
		if err := tx.Create(&attendances).Error; err != nil {
			return err
		}

		// Seed sample leave requests & pending approvals.
		leaveStart1 := now.AddDate(0, 0, 3)
		leaveEnd1 := now.AddDate(0, 0, 4)
		lr1 := model.LeaveRequest{
			EmployeeID: staff[0].ID, LeaveTypeID: leaveTypes[0].ID,
			StartDate: leaveStart1, EndDate: leaveEnd1, TotalDays: 2,
			Reason: "Acara keluarga di luar kota", Status: "pending_manager",
			CurrentApproverID: &engMgr.ID, SubmittedAt: now.Add(-4 * time.Hour),
		}
		lr2 := model.LeaveRequest{
			EmployeeID: staff[2].ID, LeaveTypeID: leaveTypes[1].ID,
			StartDate: now, EndDate: now, TotalDays: 1,
			Reason: "Kontrol kesehatan rutin", Status: "pending_hr",
			SubmittedAt: now.Add(-12 * time.Hour),
		}
		lr3 := model.LeaveRequest{
			EmployeeID: staff[5].ID, LeaveTypeID: leaveTypes[0].ID,
			StartDate: now, EndDate: now, TotalDays: 1,
			Reason: "Keperluan administrasi keluarga", Status: "approved",
			SubmittedAt: now.Add(-48 * time.Hour),
		}
		if err := tx.Create(&[]model.LeaveRequest{lr1, lr2, lr3}).Error; err != nil {
			return err
		}

		approvals := []model.Approval{
			{EntityType: "leave_request", EntityID: lr1.ID, StepOrder: 1, ApproverRole: "manager", ApproverID: &engMgr.ID, Status: "pending"},
			{EntityType: "leave_request", EntityID: lr2.ID, StepOrder: 2, ApproverRole: "hr_admin", Status: "pending"},
		}
		if err := tx.Create(&approvals).Error; err != nil {
			return err
		}

		// Seed current month payroll period (paid/approved summary for dashboard).
		pStart := time.Date(now.Year(), now.Month(), 1, 0, 0, 0, 0, time.Local)
		pEnd := pStart.AddDate(0, 1, -1)
		pPay := time.Date(now.Year(), now.Month(), 25, 0, 0, 0, 0, time.Local)
		period := model.PayrollPeriod{
			PeriodCode: now.Format("2006-01"),
			PeriodName: now.Format("January 2006"),
			StartDate:  pStart,
			EndDate:    pEnd,
			PayDate:    pPay,
			Status:     "approved",
			CreatedBy:  &users[0].ID,
		}
		if err := tx.Create(&period).Error; err != nil {
			return err
		}

		var fixedAllow float64
		for _, comp := range components {
			fixedAllow += comp.DefaultAmount
		}
		for _, emp := range allEmployees {
			calc := service.CalculateEmployeePayroll(service.PayrollCalcInput{
				BaseSalary:      emp.BaseSalary,
				FixedAllowances: fixedAllow,
				OvertimeMinutes: 120,
			})
			pr := model.Payroll{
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
				PresentDays:     21,
				LateDays:        1,
				Status:          "approved",
			}
			if err := tx.Create(&pr).Error; err != nil {
				return err
			}
		}

		return nil
	})
}

func ensureDefaultCompanyProfile(db *gorm.DB) error {
	var count int64
	if err := db.Model(&model.CompanyProfile{}).Count(&count).Error; err != nil {
		return err
	}
	if count > 0 {
		return nil
	}

	cp := model.CompanyProfile{
		CompanyName:    "PT Nusantara Digital Teknologi",
		Tagline:        "Semua urusan kerja, dalam satu genggaman.",
		Description:    "PT Nusantara Digital Teknologi adalah perusahaan solusi teknologi enterprise yang menghadirkan ekosistem kerja modern, transparan, dan terintegrasi bagi seluruh karyawan melalui Employee Self-Service.",
		Address:        "Jl. Jend. Sudirman Kav. 52-53, Jakarta Selatan",
		WorkHoursLabel: "08-17",
	}
	return db.Create(&cp).Error
}

func ensureDefaultOfficeLocation(db *gorm.DB) error {
	const (
		targetLat  = -6.249271892416404
		targetLng  = 107.07494873986988
		targetName = "Kantor Utama"
		targetAddr = "Bekasi, Jawa Barat"
	)

	var count int64
	if err := db.Model(&model.OfficeLocation{}).Count(&count).Error; err != nil {
		return err
	}
	if count > 0 {
		// Update existing default office if it still points to the old Jakarta seed.
		return db.Model(&model.OfficeLocation{}).
			Where("name = ? OR (ABS(latitude - ?) < 0.0001 AND ABS(longitude - ?) < 0.0001)",
				"Kantor Pusat Jakarta", -6.225014, 106.809561).
			Updates(map[string]any{
				"name":      targetName,
				"address":   targetAddr,
				"latitude":  targetLat,
				"longitude": targetLng,
			}).Error
	}

	addr := targetAddr
	office := model.OfficeLocation{
		Name:            targetName,
		Address:         &addr,
		Latitude:        targetLat,
		Longitude:       targetLng,
		RadiusMeters:    200,
		EnforceGeofence: true,
		IsActive:        true,
	}
	return db.Create(&office).Error
}

func ensureESSSeedData(db *gorm.DB) error {
	// Seed Indonesian holidays if empty.
	var holCount int64
	if err := db.Model(&model.Holiday{}).Count(&holCount).Error; err == nil && holCount == 0 {
		holidays := []model.Holiday{
			{HolidayDate: time.Date(2026, 1, 1, 0, 0, 0, 0, time.Local), Name: "Tahun Baru Masehi", IsNational: true},
			{HolidayDate: time.Date(2026, 3, 20, 0, 0, 0, 0, time.Local), Name: "Hari Raya Idul Fitri 1447 H", IsNational: true},
			{HolidayDate: time.Date(2026, 5, 1, 0, 0, 0, 0, time.Local), Name: "Hari Buruh Internasional", IsNational: true},
			{HolidayDate: time.Date(2026, 8, 17, 0, 0, 0, 0, time.Local), Name: "Hari Kemerdekaan RI", IsNational: true},
			{HolidayDate: time.Date(2026, 12, 25, 0, 0, 0, 0, time.Local), Name: "Hari Raya Natal", IsNational: true},
		}
		if err := db.Create(&holidays).Error; err != nil {
			return err
		}
	}

	// Seed HR announcements if empty.
	var annCount int64
	if err := db.Model(&model.Announcement{}).Count(&annCount).Error; err == nil && annCount == 0 {
		now := time.Now()
		announcements := []model.Announcement{
			{
				Title:       "Pemberlakuan Absensi GPS & Selfie Check-In",
				Content:     "Seluruh karyawan diharapkan melakukan Clock-In melalui portal web atau aplikasi HRIS Mobile dengan GPS aktif dalam radius 200 meter dari Kantor Pusat.",
				Category:    "policy",
				IsPinned:    true,
				PublishedAt: now.Add(-24 * time.Hour),
			},
			{
				Title:       "Jadwal Cut-Off Payroll & Pengajuan Lembur Bulanan",
				Content:     "Pengajuan cuti, koreksi absensi, dan lembur bulan berjalan paling lambat disetujui pada tanggal 22 setiap bulan agar masuk ke periode penggajian tanggal 25.",
				Category:    "payroll",
				IsPinned:    false,
				PublishedAt: now.Add(-2 * time.Hour),
			},
		}
		if err := db.Create(&announcements).Error; err != nil {
			return err
		}
	}

	// Enrich seeded employees with realistic Bank / BPJS / NPWP / Phone fields when blank.
	var emps []model.Employee
	if err := db.Where("bank_name IS NULL").Find(&emps).Error; err == nil {
		for idx, emp := range emps {
			bank := "BCA"
			acct := fmt.Sprintf("5220%06d", 100400+idx)
			npwp := fmt.Sprintf("09.254.294.%d-017.000", idx+1)
			bpjsKes := fmt.Sprintf("00014829%05d", idx+10)
			bpjsTK := fmt.Sprintf("23019482%05d", idx+20)
			phone := fmt.Sprintf("0812-8800-%04d", 1010+idx)
			_ = db.Model(&emp).Updates(map[string]interface{}{
				"phone":                   phone,
				"bank_name":               bank,
				"bank_account_number":     acct,
				"npwp":                    npwp,
				"bpjs_kesehatan_no":       bpjsKes,
				"bpjs_ketenagakerjaan_no": bpjsTK,
			}).Error
		}
	}

	// Ensure seeded payroll rows also have breakdown items for My Payslip view.
	var itemCount int64
	if err := db.Model(&model.PayrollItem{}).Count(&itemCount).Error; err == nil && itemCount == 0 {
		var prs []model.Payroll
		if err := db.Find(&prs).Error; err == nil {
			for _, pr := range prs {
				items := []model.PayrollItem{
					{PayrollID: pr.ID, ComponentName: "Gaji Pokok", ComponentType: "earning", Amount: pr.BaseSalary},
					{PayrollID: pr.ID, ComponentName: "Tunjangan Tetap (Transport, Makan, Komunikasi)", ComponentType: "earning", Amount: pr.TotalAllowances},
				}
				if pr.OvertimePay > 0 {
					items = append(items, model.PayrollItem{PayrollID: pr.ID, ComponentName: "Uang Lembur", ComponentType: "earning", Amount: pr.OvertimePay})
				}
				items = append(items,
					model.PayrollItem{PayrollID: pr.ID, ComponentName: "BPJS Kesehatan & JHT (Karyawan)", ComponentType: "deduction", Amount: pr.BPJSDeduction},
					model.PayrollItem{PayrollID: pr.ID, ComponentName: "Estimasi PPh 21", ComponentType: "deduction", Amount: pr.TaxPPh21},
				)
				_ = db.Create(&items).Error
			}
		}
	}

	return nil
}

func ensureAdditionalLeaveTypesAndBalances(db *gorm.DB) error {
	extraTypes := []model.LeaveType{
		{
			Code:               "IMPORTANT",
			Name:               "Cuti Penting",
			DefaultDaysPerYear: 3,
			IsPaid:             true,
			RequiresAttachment: false,
		},
	}

	year := uint16(time.Now().Year())
	var employees []model.Employee
	if err := db.Select("id").Find(&employees).Error; err != nil {
		return err
	}

	return db.Transaction(func(tx *gorm.DB) error {
		for _, spec := range extraTypes {
			var lt model.LeaveType
			if err := tx.Where("code = ?", spec.Code).First(&lt).Error; err != nil {
				if err != gorm.ErrRecordNotFound {
					return err
				}
				lt = spec
				if err := tx.Create(&lt).Error; err != nil {
					return err
				}
			}
			for _, emp := range employees {
				var count int64
				if err := tx.Model(&model.LeaveBalance{}).
					Where("employee_id = ? AND leave_type_id = ? AND year = ?", emp.ID, lt.ID, year).
					Count(&count).Error; err != nil {
					return err
				}
				if count == 0 {
					bal := model.LeaveBalance{
						EmployeeID:    emp.ID,
						LeaveTypeID:   lt.ID,
						Year:          year,
						AllocatedDays: lt.DefaultDaysPerYear,
						UsedDays:      0,
						RemainingDays: lt.DefaultDaysPerYear,
					}
					if err := tx.Create(&bal).Error; err != nil {
						return err
					}
				}
			}
		}
		return nil
	})
}
