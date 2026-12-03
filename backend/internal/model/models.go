package model

import "time"

type Department struct {
	ID          uint64    `gorm:"primaryKey;autoIncrement" json:"id"`
	Code        string    `gorm:"size:20;uniqueIndex;not null" json:"code"`
	Name        string    `gorm:"size:100;not null" json:"name"`
	Description *string   `gorm:"type:text" json:"description"`
	CreatedAt   time.Time `json:"created_at"`
	UpdatedAt   time.Time `json:"updated_at"`
}

type Position struct {
	ID            uint64      `gorm:"primaryKey;autoIncrement" json:"id"`
	DepartmentID  uint64      `gorm:"not null;index" json:"department_id"`
	Department    *Department `gorm:"foreignKey:DepartmentID" json:"department,omitempty"`
	Code          string      `gorm:"size:20;uniqueIndex;not null" json:"code"`
	Title         string      `gorm:"size:100;not null" json:"title"`
	Level         string      `gorm:"size:50;not null;default:'Staff'" json:"level"`
	BaseSalaryMin float64     `gorm:"type:decimal(15,2);not null;default:0" json:"base_salary_min"`
	BaseSalaryMax float64     `gorm:"type:decimal(15,2);not null;default:0" json:"base_salary_max"`
	CreatedAt     time.Time   `json:"created_at"`
	UpdatedAt     time.Time   `json:"updated_at"`
}

type User struct {
	ID           uint64     `gorm:"primaryKey;autoIncrement" json:"id"`
	Email        string     `gorm:"size:150;uniqueIndex;not null" json:"email"`
	PasswordHash string     `gorm:"size:255;not null" json:"-"`
	Role         string     `gorm:"type:enum('hr_admin','manager','employee');not null;default:'employee'" json:"role"`
	IsActive     bool       `gorm:"not null;default:true" json:"is_active"`
	LastLoginAt  *time.Time `json:"last_login_at"`
	CreatedAt    time.Time  `json:"created_at"`
	UpdatedAt    time.Time  `json:"updated_at"`
}

type Employee struct {
	ID                    uint64      `gorm:"primaryKey;autoIncrement" json:"id"`
	UserID                *uint64     `gorm:"uniqueIndex" json:"user_id"`
	User                  *User       `gorm:"foreignKey:UserID" json:"user,omitempty"`
	EmployeeCode          string      `gorm:"size:30;uniqueIndex;not null" json:"employee_code"`
	FullName              string      `gorm:"size:150;not null" json:"full_name"`
	Email                 string      `gorm:"size:150;uniqueIndex;not null" json:"email"`
	Phone                 *string     `gorm:"size:30" json:"phone"`
	DepartmentID          uint64      `gorm:"not null;index" json:"department_id"`
	Department            *Department `gorm:"foreignKey:DepartmentID" json:"department,omitempty"`
	PositionID            uint64      `gorm:"not null;index" json:"position_id"`
	Position              *Position   `gorm:"foreignKey:PositionID" json:"position,omitempty"`
	ManagerID             *uint64     `gorm:"index" json:"manager_id"`
	Manager               *Employee   `gorm:"foreignKey:ManagerID" json:"manager,omitempty"`
	EmploymentStatus      string      `gorm:"type:enum('permanent','contract','probation','intern','resigned');not null;default:'permanent'" json:"employment_status"`
	JoinDate              time.Time   `gorm:"type:date;not null" json:"join_date"`
	ResignDate            *time.Time  `gorm:"type:date" json:"resign_date"`
	BaseSalary            float64     `gorm:"type:decimal(15,2);not null;default:0" json:"base_salary"`
	BankName              *string     `gorm:"size:80" json:"bank_name"`
	BankAccountNumber     *string     `gorm:"size:60" json:"bank_account_number"`
	NPWP                  *string     `gorm:"size:40" json:"npwp"`
	BPJSKesehatanNo       *string     `gorm:"size:40" json:"bpjs_kesehatan_no"`
	BPJSKetenagakerjaanNo *string     `gorm:"size:40" json:"bpjs_ketenagakerjaan_no"`
	AvatarURL             *string     `gorm:"size:500" json:"avatar_url"`
	CreatedAt             time.Time   `json:"created_at"`
	UpdatedAt             time.Time   `json:"updated_at"`
}

type Shift struct {
	ID                   uint64    `gorm:"primaryKey;autoIncrement" json:"id"`
	Name                 string    `gorm:"size:80;not null" json:"name"`
	StartTime            string    `gorm:"type:time;not null" json:"start_time"`
	EndTime              string    `gorm:"type:time;not null" json:"end_time"`
	LateToleranceMinutes int       `gorm:"not null;default:15" json:"late_tolerance_minutes"`
	IsDefault            bool      `gorm:"not null;default:false" json:"is_default"`
	CreatedAt            time.Time `json:"created_at"`
	UpdatedAt            time.Time `json:"updated_at"`
}

type OfficeLocation struct {
	ID              uint64    `gorm:"primaryKey;autoIncrement" json:"id"`
	Name            string    `gorm:"size:120;not null" json:"name"`
	Address         *string   `gorm:"size:255" json:"address"`
	Latitude        float64   `gorm:"type:decimal(10,7);not null" json:"latitude"`
	Longitude       float64   `gorm:"type:decimal(10,7);not null" json:"longitude"`
	RadiusMeters    int       `gorm:"not null;default:200" json:"radius_meters"`
	EnforceGeofence bool      `gorm:"not null;default:true" json:"enforce_geofence"`
	IsActive        bool      `gorm:"not null;default:true" json:"is_active"`
	CreatedAt       time.Time `json:"created_at"`
	UpdatedAt       time.Time `json:"updated_at"`
}

type Attendance struct {
	ID                    uint64          `gorm:"primaryKey;autoIncrement" json:"id"`
	EmployeeID            uint64          `gorm:"not null;index" json:"employee_id"`
	Employee              *Employee       `gorm:"foreignKey:EmployeeID" json:"employee,omitempty"`
	ShiftID               uint64          `gorm:"not null" json:"shift_id"`
	Shift                 *Shift          `gorm:"foreignKey:ShiftID" json:"shift,omitempty"`
	OfficeLocationID      *uint64         `gorm:"index" json:"office_location_id"`
	OfficeLocation        *OfficeLocation `gorm:"foreignKey:OfficeLocationID" json:"office_location,omitempty"`
	AttendanceDate        time.Time       `gorm:"type:date;not null" json:"attendance_date"`
	ClockIn               *time.Time      `json:"clock_in"`
	ClockOut              *time.Time      `json:"clock_out"`
	Status                string          `gorm:"type:enum('present','late','absent','leave','holiday');not null;default:'present'" json:"status"`
	WorkMinutes           int             `gorm:"not null;default:0" json:"work_minutes"`
	OvertimeMinutes       int             `gorm:"not null;default:0" json:"overtime_minutes"`
	ClockInIP             *string         `gorm:"size:45" json:"clock_in_ip"`
	ClockInLat            *float64        `gorm:"type:decimal(10,7)" json:"clock_in_lat"`
	ClockInLng            *float64        `gorm:"type:decimal(10,7)" json:"clock_in_lng"`
	ClockInDistanceMeters *int            `json:"clock_in_distance_meters"`
	ClockInPhotoURL       *string         `gorm:"size:500" json:"clock_in_photo_url"`
	Notes                 *string         `gorm:"type:text" json:"notes"`
	CreatedAt             time.Time       `json:"created_at"`
	UpdatedAt             time.Time       `json:"updated_at"`
}

type LeaveType struct {
	ID                 uint64    `gorm:"primaryKey;autoIncrement" json:"id"`
	Code               string    `gorm:"size:30;uniqueIndex;not null" json:"code"`
	Name               string    `gorm:"size:100;not null" json:"name"`
	DefaultDaysPerYear float64   `gorm:"type:decimal(5,2);not null;default:12" json:"default_days_per_year"`
	IsPaid             bool      `gorm:"not null;default:true" json:"is_paid"`
	RequiresAttachment bool      `gorm:"not null;default:false" json:"requires_attachment"`
	CreatedAt          time.Time `json:"created_at"`
	UpdatedAt          time.Time `json:"updated_at"`
}

type LeaveBalance struct {
	ID            uint64     `gorm:"primaryKey;autoIncrement" json:"id"`
	EmployeeID    uint64     `gorm:"not null" json:"employee_id"`
	Employee      *Employee  `gorm:"foreignKey:EmployeeID" json:"employee,omitempty"`
	LeaveTypeID   uint64     `gorm:"not null" json:"leave_type_id"`
	LeaveType     *LeaveType `gorm:"foreignKey:LeaveTypeID" json:"leave_type,omitempty"`
	Year          uint16     `gorm:"not null" json:"year"`
	AllocatedDays float64    `gorm:"type:decimal(5,2);not null;default:0" json:"allocated_days"`
	UsedDays      float64    `gorm:"type:decimal(5,2);not null;default:0" json:"used_days"`
	RemainingDays float64    `gorm:"type:decimal(5,2);not null;default:0" json:"remaining_days"`
	CreatedAt     time.Time  `json:"created_at"`
	UpdatedAt     time.Time  `json:"updated_at"`
}

type LeaveRequest struct {
	ID                uint64     `gorm:"primaryKey;autoIncrement" json:"id"`
	EmployeeID        uint64     `gorm:"not null;index" json:"employee_id"`
	Employee          *Employee  `gorm:"foreignKey:EmployeeID" json:"employee,omitempty"`
	LeaveTypeID       uint64     `gorm:"not null" json:"leave_type_id"`
	LeaveType         *LeaveType `gorm:"foreignKey:LeaveTypeID" json:"leave_type,omitempty"`
	StartDate         time.Time  `gorm:"type:date;not null" json:"start_date"`
	EndDate           time.Time  `gorm:"type:date;not null" json:"end_date"`
	TotalDays         float64    `gorm:"type:decimal(5,2);not null" json:"total_days"`
	Reason            string     `gorm:"type:text;not null" json:"reason"`
	AttachmentURL     *string    `gorm:"size:500" json:"attachment_url"`
	Status            string     `gorm:"type:enum('pending_manager','pending_hr','approved','rejected','cancelled');not null;default:'pending_manager'" json:"status"`
	CurrentApproverID *uint64    `gorm:"index" json:"current_approver_id"`
	CurrentApprover   *Employee  `gorm:"foreignKey:CurrentApproverID" json:"current_approver,omitempty"`
	DecisionComment   *string    `gorm:"-" json:"decision_comment,omitempty"`
	SubmittedAt       time.Time  `gorm:"not null" json:"submitted_at"`
	CreatedAt         time.Time  `json:"created_at"`
	UpdatedAt         time.Time  `json:"updated_at"`
}

type PayrollPeriod struct {
	ID         uint64    `gorm:"primaryKey;autoIncrement" json:"id"`
	PeriodCode string    `gorm:"size:20;uniqueIndex;not null" json:"period_code"`
	PeriodName string    `gorm:"size:100;not null" json:"period_name"`
	StartDate  time.Time `gorm:"type:date;not null" json:"start_date"`
	EndDate    time.Time `gorm:"type:date;not null" json:"end_date"`
	PayDate    time.Time `gorm:"type:date;not null" json:"pay_date"`
	Status     string    `gorm:"type:enum('draft','pending_approval','approved','paid');not null;default:'draft'" json:"status"`
	CreatedBy  *uint64   `json:"created_by"`
	CreatedAt  time.Time `json:"created_at"`
	UpdatedAt  time.Time `json:"updated_at"`
}

type SalaryComponent struct {
	ID            uint64    `gorm:"primaryKey;autoIncrement" json:"id"`
	Code          string    `gorm:"size:30;uniqueIndex;not null" json:"code"`
	Name          string    `gorm:"size:100;not null" json:"name"`
	ComponentType string    `gorm:"type:enum('earning','deduction');not null" json:"component_type"`
	IsTaxable     bool      `gorm:"not null;default:true" json:"is_taxable"`
	IsFixed       bool      `gorm:"not null;default:true" json:"is_fixed"`
	DefaultAmount float64   `gorm:"type:decimal(15,2);not null;default:0" json:"default_amount"`
	CreatedAt     time.Time `json:"created_at"`
	UpdatedAt     time.Time `json:"updated_at"`
}

type Payroll struct {
	ID              uint64         `gorm:"primaryKey;autoIncrement" json:"id"`
	PayrollPeriodID uint64         `gorm:"not null" json:"payroll_period_id"`
	PayrollPeriod   *PayrollPeriod `gorm:"foreignKey:PayrollPeriodID" json:"payroll_period,omitempty"`
	EmployeeID      uint64         `gorm:"not null" json:"employee_id"`
	Employee        *Employee      `gorm:"foreignKey:EmployeeID" json:"employee,omitempty"`
	BaseSalary      float64        `gorm:"type:decimal(15,2);not null;default:0" json:"base_salary"`
	TotalAllowances float64        `gorm:"type:decimal(15,2);not null;default:0" json:"total_allowances"`
	OvertimePay     float64        `gorm:"type:decimal(15,2);not null;default:0" json:"overtime_pay"`
	GrossSalary     float64        `gorm:"type:decimal(15,2);not null;default:0" json:"gross_salary"`
	TotalDeductions float64        `gorm:"type:decimal(15,2);not null;default:0" json:"total_deductions"`
	BPJSDeduction   float64        `gorm:"column:bpjs_deduction;type:decimal(15,2);not null;default:0" json:"bpjs_deduction"`
	TaxPPh21        float64        `gorm:"column:tax_pph21;type:decimal(15,2);not null;default:0" json:"tax_pph21"`
	NetSalary       float64        `gorm:"type:decimal(15,2);not null;default:0" json:"net_salary"`
	WorkingDays     int            `gorm:"not null;default:0" json:"working_days"`
	PresentDays     int            `gorm:"not null;default:0" json:"present_days"`
	LateDays        int            `gorm:"not null;default:0" json:"late_days"`
	Status          string         `gorm:"type:enum('draft','pending_approval','approved','paid');not null;default:'draft'" json:"status"`
	PaidAt          *time.Time     `json:"paid_at"`
	Items           []PayrollItem  `gorm:"foreignKey:PayrollID" json:"items,omitempty"`
	CreatedAt       time.Time      `json:"created_at"`
	UpdatedAt       time.Time      `json:"updated_at"`
}

type PayrollItem struct {
	ID                uint64    `gorm:"primaryKey;autoIncrement" json:"id"`
	PayrollID         uint64    `gorm:"not null;index" json:"payroll_id"`
	SalaryComponentID *uint64   `json:"salary_component_id"`
	ComponentName     string    `gorm:"size:100;not null" json:"component_name"`
	ComponentType     string    `gorm:"type:enum('earning','deduction');not null" json:"component_type"`
	Amount            float64   `gorm:"type:decimal(15,2);not null;default:0" json:"amount"`
	Notes             *string   `gorm:"size:255" json:"notes"`
	CreatedAt         time.Time `json:"created_at"`
}

type Approval struct {
	ID           uint64     `gorm:"primaryKey;autoIncrement" json:"id"`
	EntityType   string     `gorm:"type:enum('leave_request','payroll_period','overtime','attendance_correction');not null" json:"entity_type"`
	EntityID     uint64     `gorm:"not null" json:"entity_id"`
	StepOrder    uint8      `gorm:"not null;default:1" json:"step_order"`
	ApproverRole string     `gorm:"type:enum('manager','hr_admin');not null" json:"approver_role"`
	ApproverID   *uint64    `json:"approver_id"`
	Approver     *Employee  `gorm:"foreignKey:ApproverID" json:"approver,omitempty"`
	Status       string     `gorm:"type:enum('pending','approved','rejected');not null;default:'pending'" json:"status"`
	Comment      *string    `gorm:"type:text" json:"comment"`
	ActedAt      *time.Time `json:"acted_at"`
	CreatedAt    time.Time  `json:"created_at"`
	UpdatedAt    time.Time  `json:"updated_at"`
}

type OvertimeRequest struct {
	ID                uint64    `gorm:"primaryKey;autoIncrement" json:"id"`
	EmployeeID        uint64    `gorm:"not null;index" json:"employee_id"`
	Employee          *Employee `gorm:"foreignKey:EmployeeID" json:"employee,omitempty"`
	OvertimeDate      time.Time `gorm:"type:date;not null" json:"overtime_date"`
	StartTime         string    `gorm:"type:time;not null" json:"start_time"`
	EndTime           string    `gorm:"type:time;not null" json:"end_time"`
	DurationMinutes   int       `gorm:"not null;default:0" json:"duration_minutes"`
	Reason            string    `gorm:"type:text;not null" json:"reason"`
	Status            string    `gorm:"type:enum('pending_manager','pending_hr','approved','rejected','cancelled');not null;default:'pending_manager'" json:"status"`
	CurrentApproverID *uint64   `gorm:"index" json:"current_approver_id"`
	DecisionComment   *string   `gorm:"-" json:"decision_comment,omitempty"`
	SubmittedAt       time.Time `gorm:"not null" json:"submitted_at"`
	CreatedAt         time.Time `json:"created_at"`
	UpdatedAt         time.Time `json:"updated_at"`
}

type AttendanceCorrection struct {
	ID                uint64     `gorm:"primaryKey;autoIncrement" json:"id"`
	EmployeeID        uint64     `gorm:"not null;index" json:"employee_id"`
	Employee          *Employee  `gorm:"foreignKey:EmployeeID" json:"employee,omitempty"`
	AttendanceDate    time.Time  `gorm:"type:date;not null" json:"attendance_date"`
	RequestedClockIn  time.Time  `gorm:"not null" json:"requested_clock_in"`
	RequestedClockOut *time.Time `json:"requested_clock_out"`
	Reason            string     `gorm:"type:text;not null" json:"reason"`
	Status            string     `gorm:"type:enum('pending_manager','pending_hr','approved','rejected','cancelled');not null;default:'pending_manager'" json:"status"`
	CurrentApproverID *uint64    `gorm:"index" json:"current_approver_id"`
	DecisionComment   *string    `gorm:"-" json:"decision_comment,omitempty"`
	SubmittedAt       time.Time  `gorm:"not null" json:"submitted_at"`
	CreatedAt         time.Time  `json:"created_at"`
	UpdatedAt         time.Time  `json:"updated_at"`
}

type Announcement struct {
	ID          uint64    `gorm:"primaryKey;autoIncrement" json:"id"`
	Title       string    `gorm:"size:180;not null" json:"title"`
	Content     string    `gorm:"type:text;not null" json:"content"`
	Category    string    `gorm:"type:enum('general','policy','holiday','payroll');not null;default:'general'" json:"category"`
	IsPinned    bool      `gorm:"not null;default:false" json:"is_pinned"`
	PublishedAt time.Time `gorm:"not null" json:"published_at"`
	CreatedBy   *uint64   `json:"created_by"`
	CreatedAt   time.Time `json:"created_at"`
	UpdatedAt   time.Time `json:"updated_at"`
}

type Holiday struct {
	ID          uint64    `gorm:"primaryKey;autoIncrement" json:"id"`
	HolidayDate time.Time `gorm:"type:date;uniqueIndex;not null" json:"holiday_date"`
	Name        string    `gorm:"size:150;not null" json:"name"`
	IsNational  bool      `gorm:"not null;default:true" json:"is_national"`
	CreatedAt   time.Time `json:"created_at"`
}

type AuditLog struct {
	ID          uint64    `gorm:"primaryKey;autoIncrement" json:"id"`
	ActorUserID *uint64   `json:"actor_user_id"`
	Action      string    `gorm:"size:100;not null" json:"action"`
	EntityType  string    `gorm:"size:100;not null" json:"entity_type"`
	EntityID    *uint64   `json:"entity_id"`
	OldValues   *string   `gorm:"type:longtext" json:"old_values"`
	NewValues   *string   `gorm:"type:longtext" json:"new_values"`
	IPAddress   *string   `gorm:"size:45" json:"ip_address"`
	CreatedAt   time.Time `json:"created_at"`
}

type CompanyProfile struct {
	ID             uint64    `gorm:"primaryKey;autoIncrement" json:"id"`
	CompanyName    string    `gorm:"size:160;not null" json:"company_name"`
	Tagline        string    `gorm:"size:255;not null" json:"tagline"`
	Description    string    `gorm:"type:text;not null" json:"description"`
	Address        string    `gorm:"size:255;not null" json:"address"`
	WorkHoursLabel string    `gorm:"size:40;not null;default:'08-17'" json:"work_hours_label"`
	CreatedAt      time.Time `json:"created_at"`
	UpdatedAt      time.Time `json:"updated_at"`
}

type UserSession struct {
	ID           uint64     `gorm:"primaryKey;autoIncrement" json:"id"`
	UserID       uint64     `gorm:"not null;index" json:"user_id"`
	TokenID      string     `gorm:"size:64;uniqueIndex;not null" json:"token_id"`
	DeviceName   string     `gorm:"size:120;not null" json:"device_name"`
	IPAddress    string     `gorm:"size:45;not null" json:"ip_address"`
	LastActiveAt time.Time  `gorm:"not null" json:"last_active_at"`
	ExpiresAt    time.Time  `gorm:"not null" json:"expires_at"`
	RevokedAt    *time.Time `json:"revoked_at"`
	CreatedAt    time.Time  `json:"created_at"`
}

type Notification struct {
	ID            uint64    `gorm:"primaryKey;autoIncrement" json:"id"`
	UserID        uint64    `gorm:"not null;index" json:"user_id"`
	Title         string    `gorm:"size:160;not null" json:"title"`
	Body          string    `gorm:"type:text;not null" json:"body"`
	Category      string    `gorm:"size:40;not null;default:'general'" json:"category"`
	ReferenceType *string   `gorm:"size:50" json:"reference_type"`
	ReferenceID   *uint64   `json:"reference_id"`
	IsRead        bool      `gorm:"not null;default:false" json:"is_read"`
	CreatedAt     time.Time `json:"created_at"`
}

type DeviceToken struct {
	ID        uint64    `gorm:"primaryKey;autoIncrement" json:"id"`
	UserID    uint64    `gorm:"not null;index" json:"user_id"`
	Platform  string    `gorm:"size:20;not null" json:"platform"`
	Token     string    `gorm:"size:500;not null" json:"token"`
	CreatedAt time.Time `json:"created_at"`
	UpdatedAt time.Time `json:"updated_at"`
}
