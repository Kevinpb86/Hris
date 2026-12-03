package handler

import (
	"encoding/json"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"golang.org/x/crypto/bcrypt"
	"gorm.io/gorm"
	"hris-backend/internal/config"
	"hris-backend/internal/model"
	"hris-backend/internal/service"
)

type EmployeeHandler struct {
	db  *gorm.DB
	cfg *config.Config
}

func NewEmployeeHandler(db *gorm.DB, cfgs ...*config.Config) *EmployeeHandler {
	var cfg *config.Config
	if len(cfgs) > 0 {
		cfg = cfgs[0]
	}
	return &EmployeeHandler{db: db, cfg: cfg}
}

func (h *EmployeeHandler) List(c *gin.Context) {
	search := c.Query("search")
	departmentID := c.Query("department_id")
	status := c.Query("status")

	page, _ := strconv.Atoi(c.DefaultQuery("page", "1"))
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "20"))
	if page < 1 {
		page = 1
	}
	if limit < 1 || limit > 100 {
		limit = 20
	}

	query := h.db.Model(&model.Employee{}).
		Preload("Department").
		Preload("Position").
		Preload("Manager")

	if search != "" {
		like := "%" + search + "%"
		query = query.Where("full_name LIKE ? OR employee_code LIKE ? OR email LIKE ?", like, like, like)
	}
	if departmentID != "" {
		query = query.Where("department_id = ?", departmentID)
	}
	if status != "" {
		query = query.Where("employment_status = ?", status)
	}

	var total int64
	if err := query.Count(&total).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to count employees")
		return
	}

	var employees []model.Employee
	if err := query.Order("id DESC").Offset((page - 1) * limit).Limit(limit).Find(&employees).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to fetch employees")
		return
	}

	OK(c, "employees loaded", gin.H{
		"items": employees,
		"meta": gin.H{
			"page":  page,
			"limit": limit,
			"total": total,
		},
	})
}

func (h *EmployeeHandler) Get(c *gin.Context) {
	id, ok := ParseUintParam(c, "id")
	if !ok {
		return
	}

	var emp model.Employee
	if err := h.db.Preload("Department").Preload("Position").Preload("Manager").Preload("User").
		First(&emp, id).Error; err != nil {
		Fail(c, http.StatusNotFound, "employee not found")
		return
	}

	OK(c, "employee loaded", emp)
}

type createEmployeeRequest struct {
	EmployeeCode          string  `json:"employee_code" binding:"required"`
	FullName              string  `json:"full_name" binding:"required"`
	Email                 string  `json:"email" binding:"required,email"`
	Phone                 *string `json:"phone"`
	DepartmentID          uint64  `json:"department_id" binding:"required"`
	PositionID            uint64  `json:"position_id" binding:"required"`
	ManagerID             *uint64 `json:"manager_id"`
	EmploymentStatus      string  `json:"employment_status" binding:"required,oneof=permanent contract probation intern"`
	JoinDate              string  `json:"join_date" binding:"required"`
	BaseSalary            float64 `json:"base_salary" binding:"gte=0"`
	BankName              *string `json:"bank_name"`
	BankAccountNumber     *string `json:"bank_account_number"`
	NPWP                  *string `json:"npwp"`
	BPJSKesehatanNo       *string `json:"bpjs_kesehatan_no"`
	BPJSKetenagakerjaanNo *string `json:"bpjs_ketenagakerjaan_no"`
	CreateUserLogin       bool    `json:"create_user_login"`
	Role                  string  `json:"role"`
	InitialPassword       string  `json:"initial_password"`
}

func (h *EmployeeHandler) Create(c *gin.Context) {
	var req createEmployeeRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		Fail(c, http.StatusBadRequest, err.Error())
		return
	}

	joinDate, err := time.Parse("2006-01-02", req.JoinDate)
	if err != nil {
		Fail(c, http.StatusBadRequest, "join_date must be YYYY-MM-DD")
		return
	}

	actorID, _ := GetUserID(c)
	var createdEmp model.Employee

	err = h.db.Transaction(func(tx *gorm.DB) error {
		var userID *uint64
		if req.CreateUserLogin {
			role := req.Role
			if role == "" {
				role = "employee"
			}
			rawPass := req.InitialPassword
			if rawPass == "" {
				rawPass = "Hris12345!"
			}
			hash, hashErr := bcrypt.GenerateFromPassword([]byte(rawPass), bcrypt.DefaultCost)
			if hashErr != nil {
				return hashErr
			}
			u := model.User{
				Email:        req.Email,
				PasswordHash: string(hash),
				Role:         role,
				IsActive:     true,
			}
			if err := tx.Create(&u).Error; err != nil {
				return err
			}
			userID = &u.ID
		}

		emp := model.Employee{
			UserID:                userID,
			EmployeeCode:          req.EmployeeCode,
			FullName:              req.FullName,
			Email:                 req.Email,
			Phone:                 trimOptional(req.Phone),
			DepartmentID:          req.DepartmentID,
			PositionID:            req.PositionID,
			ManagerID:             req.ManagerID,
			EmploymentStatus:      req.EmploymentStatus,
			JoinDate:              joinDate,
			BaseSalary:            req.BaseSalary,
			BankName:              trimOptional(req.BankName),
			BankAccountNumber:     trimOptional(req.BankAccountNumber),
			NPWP:                  trimOptional(req.NPWP),
			BPJSKesehatanNo:       trimOptional(req.BPJSKesehatanNo),
			BPJSKetenagakerjaanNo: trimOptional(req.BPJSKetenagakerjaanNo),
		}
		if err := tx.Create(&emp).Error; err != nil {
			return err
		}

		// Provision leave balances for the current year from all leave types.
		var leaveTypes []model.LeaveType
		if err := tx.Find(&leaveTypes).Error; err == nil {
			year := uint16(time.Now().Year())
			for _, lt := range leaveTypes {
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

		payloadBytes, _ := json.Marshal(emp)
		payloadStr := string(payloadBytes)
		ip := c.ClientIP()
		_ = tx.Create(&model.AuditLog{
			ActorUserID: &actorID,
			Action:      "CREATE_EMPLOYEE",
			EntityType:  "employee",
			EntityID:    &emp.ID,
			NewValues:   &payloadStr,
			IPAddress:   &ip,
		}).Error

		createdEmp = emp
		return nil
	})
	if err != nil {
		Fail(c, http.StatusBadRequest, "failed to create employee: "+err.Error())
		return
	}

	_ = h.db.Preload("Department").Preload("Position").Preload("Manager").First(&createdEmp, createdEmp.ID).Error
	Created(c, "employee created", createdEmp)
}

type updateEmployeeRequest struct {
	FullName              *string  `json:"full_name"`
	Phone                 *string  `json:"phone"`
	DepartmentID          *uint64  `json:"department_id"`
	PositionID            *uint64  `json:"position_id"`
	ManagerID             *uint64  `json:"manager_id"`
	EmploymentStatus      *string  `json:"employment_status"`
	BaseSalary            *float64 `json:"base_salary"`
	BankName              *string  `json:"bank_name"`
	BankAccountNumber     *string  `json:"bank_account_number"`
	NPWP                  *string  `json:"npwp"`
	BPJSKesehatanNo       *string  `json:"bpjs_kesehatan_no"`
	BPJSKetenagakerjaanNo *string  `json:"bpjs_ketenagakerjaan_no"`
}

func (h *EmployeeHandler) Update(c *gin.Context) {
	id, ok := ParseUintParam(c, "id")
	if !ok {
		return
	}

	var req updateEmployeeRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		Fail(c, http.StatusBadRequest, err.Error())
		return
	}

	actorID, _ := GetUserID(c)
	var emp model.Employee

	err := h.db.Transaction(func(tx *gorm.DB) error {
		if err := tx.First(&emp, id).Error; err != nil {
			return err
		}
		oldBytes, _ := json.Marshal(emp)
		oldStr := string(oldBytes)

		if req.FullName != nil {
			emp.FullName = *req.FullName
		}
		if req.Phone != nil {
			emp.Phone = req.Phone
		}
		if req.DepartmentID != nil {
			emp.DepartmentID = *req.DepartmentID
		}
		if req.PositionID != nil {
			emp.PositionID = *req.PositionID
		}
		if req.ManagerID != nil {
			emp.ManagerID = req.ManagerID
		}
		if req.EmploymentStatus != nil {
			emp.EmploymentStatus = *req.EmploymentStatus
		}
		if req.BaseSalary != nil {
			emp.BaseSalary = *req.BaseSalary
		}
		if req.BankName != nil {
			emp.BankName = trimOptional(req.BankName)
		}
		if req.BankAccountNumber != nil {
			emp.BankAccountNumber = trimOptional(req.BankAccountNumber)
		}
		if req.NPWP != nil {
			emp.NPWP = trimOptional(req.NPWP)
		}
		if req.BPJSKesehatanNo != nil {
			emp.BPJSKesehatanNo = trimOptional(req.BPJSKesehatanNo)
		}
		if req.BPJSKetenagakerjaanNo != nil {
			emp.BPJSKetenagakerjaanNo = trimOptional(req.BPJSKetenagakerjaanNo)
		}

		if err := tx.Save(&emp).Error; err != nil {
			return err
		}

		newBytes, _ := json.Marshal(emp)
		newStr := string(newBytes)
		ip := c.ClientIP()
		_ = tx.Create(&model.AuditLog{
			ActorUserID: &actorID,
			Action:      "UPDATE_EMPLOYEE",
			EntityType:  "employee",
			EntityID:    &emp.ID,
			OldValues:   &oldStr,
			NewValues:   &newStr,
			IPAddress:   &ip,
		}).Error
		return nil
	})
	if err != nil {
		Fail(c, http.StatusBadRequest, "failed to update employee: "+err.Error())
		return
	}

	_ = h.db.Preload("Department").Preload("Position").Preload("Manager").First(&emp, emp.ID).Error
	OK(c, "employee updated", emp)
}

func (h *EmployeeHandler) GetMyDigitalID(c *gin.Context) {
	empID, ok := GetEmployeeID(c)
	if !ok {
		Fail(c, http.StatusBadRequest, "employee profile not linked to this account")
		return
	}

	var emp model.Employee
	if err := h.db.Preload("Department").Preload("Position").First(&emp, empID).Error; err != nil {
		Fail(c, http.StatusNotFound, "employee not found")
		return
	}

	companyName := "PT Nusantara Digital Teknologi"
	var cp model.CompanyProfile
	if err := h.db.Order("id ASC").First(&cp).Error; err == nil && cp.CompanyName != "" {
		companyName = cp.CompanyName
	}

	secret := "dev-hris-local-jwt-secret-key-2026"
	if h.cfg != nil && h.cfg.JWTSecret != "" {
		secret = h.cfg.JWTSecret
	}

	now := time.Now()
	token := service.SignEmployeeBadge(secret, emp.ID, emp.EmployeeCode, now)
	dept := "-"
	if emp.Department != nil {
		dept = emp.Department.Name
	}
	pos := "-"
	if emp.Position != nil {
		pos = emp.Position.Title
	}

	OK(c, "digital id card loaded", gin.H{
		"company_name":      companyName,
		"employee_id":       emp.ID,
		"employee_code":     emp.EmployeeCode,
		"full_name":         emp.FullName,
		"department":        dept,
		"position":          pos,
		"employment_status": emp.EmploymentStatus,
		"join_date":         emp.JoinDate.Format("2006-01-02"),
		"avatar_url":        emp.AvatarURL,
		"token":             token,
		"verify_path":       "/api/v1/public/verify-badge?token=" + token,
		"issued_at":         now,
	})
}

func (h *EmployeeHandler) VerifyDigitalID(c *gin.Context) {
	token := c.Query("token")
	if token == "" {
		Fail(c, http.StatusBadRequest, "badge token is required")
		return
	}
	secret := "dev-hris-local-jwt-secret-key-2026"
	if h.cfg != nil && h.cfg.JWTSecret != "" {
		secret = h.cfg.JWTSecret
	}

	empID, code, issuedUnix, err := service.VerifyEmployeeBadge(secret, token)
	if err != nil {
		Fail(c, http.StatusUnauthorized, "invalid digital id badge: "+err.Error())
		return
	}

	var emp model.Employee
	if err := h.db.Preload("Department").Preload("Position").First(&emp, empID).Error; err != nil {
		Fail(c, http.StatusNotFound, "employee not found")
		return
	}
	if emp.EmployeeCode != code {
		Fail(c, http.StatusUnauthorized, "employee code mismatch")
		return
	}

	companyName := "PT Nusantara Digital Teknologi"
	var cp model.CompanyProfile
	if err := h.db.Order("id ASC").First(&cp).Error; err == nil && cp.CompanyName != "" {
		companyName = cp.CompanyName
	}
	dept := "-"
	if emp.Department != nil {
		dept = emp.Department.Name
	}
	pos := "-"
	if emp.Position != nil {
		pos = emp.Position.Title
	}

	OK(c, "digital id badge verified", gin.H{
		"valid":             emp.EmploymentStatus != "resigned",
		"company_name":      companyName,
		"employee_code":     emp.EmployeeCode,
		"full_name":         emp.FullName,
		"department":        dept,
		"position":          pos,
		"employment_status": emp.EmploymentStatus,
		"join_date":         emp.JoinDate.Format("2006-01-02"),
		"issued_at":         time.Unix(issuedUnix, 0),
	})
}

func trimOptional(ptr *string) *string {
	if ptr == nil {
		return nil
	}
	trimmed := strings.TrimSpace(*ptr)
	if trimmed == "" {
		return nil
	}
	return &trimmed
}

func (h *EmployeeHandler) ListDepartments(c *gin.Context) {
	var depts []model.Department
	if err := h.db.Order("name ASC").Find(&depts).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to load departments")
		return
	}
	OK(c, "departments loaded", depts)
}

func (h *EmployeeHandler) ListPositions(c *gin.Context) {
	var positions []model.Position
	query := h.db.Preload("Department").Order("title ASC")
	if deptID := c.Query("department_id"); deptID != "" {
		query = query.Where("department_id = ?", deptID)
	}
	if err := query.Find(&positions).Error; err != nil {
		Fail(c, http.StatusInternalServerError, "failed to load positions")
		return
	}
	OK(c, "positions loaded", positions)
}
