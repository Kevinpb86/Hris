package main

import (
	"log"

	"github.com/gin-gonic/gin"
	"hris-backend/internal/config"
	"hris-backend/internal/database"
	"hris-backend/internal/handler"
	"hris-backend/internal/middleware"
	"hris-backend/internal/seed"
)

func main() {
	cfg := config.Load()

	db, err := database.NewMySQL(cfg.DBDSN)
	if err != nil {
		log.Fatalf("database connection failed: %v", err)
	}

	// Ensure initial demo data exists on first boot when tables are empty.
	if err := seed.Run(db); err != nil {
		log.Printf("seed warning: %v", err)
	}

	router := gin.Default()
	router.Use(middleware.CORS(cfg.CORSAllowedOrigin))

	router.GET("/health", handler.Health(db))

	authH := handler.NewAuthHandler(db, cfg)
	dashH := handler.NewDashboardHandler(db)
	empH := handler.NewEmployeeHandler(db)
	attH := handler.NewAttendanceHandler(db)
	leaveH := handler.NewLeaveHandler(db)
	approvalH := handler.NewApprovalHandler(db)
	payrollH := handler.NewPayrollHandler(db)

	v1 := router.Group("/api/v1")
	{
		v1.POST("/auth/login", authH.Login)

		protected := v1.Group("")
		protected.Use(middleware.AuthRequired(cfg.JWTSecret))
		{
			// Accessible to all authenticated users (including employees)
			protected.GET("/auth/me", authH.Me)

			protected.GET("/attendances", attH.List)
			protected.GET("/attendances/office-location", attH.GetOfficeLocation)
			protected.PUT("/attendances/office-location", middleware.RequireRoles("hr_admin"), attH.UpdateOfficeLocation)
			protected.POST("/attendances/clock-in", attH.ClockIn)
			protected.POST("/attendances/clock-out", attH.ClockOut)

			protected.GET("/leaves/types", leaveH.ListTypes)
			protected.GET("/leaves/balances", leaveH.ListBalances)
			protected.GET("/leaves", leaveH.ListRequests)
			protected.POST("/leaves", leaveH.CreateRequest)

			// Restricted to HR Admin and Manager only
			mgmt := protected.Group("")
			mgmt.Use(middleware.RequireRoles("hr_admin", "manager"))
			{
				mgmt.GET("/dashboard/summary", dashH.Summary)

				mgmt.GET("/departments", empH.ListDepartments)
				mgmt.GET("/positions", empH.ListPositions)
				mgmt.GET("/employees", empH.List)
				mgmt.GET("/employees/:id", empH.Get)
				mgmt.POST("/employees", middleware.RequireRoles("hr_admin"), empH.Create)
				mgmt.PUT("/employees/:id", middleware.RequireRoles("hr_admin"), empH.Update)

				mgmt.GET("/approvals", approvalH.List)
				mgmt.POST("/approvals/:id/decide", approvalH.Decide)

				mgmt.GET("/payroll/periods", payrollH.ListPeriods)
				mgmt.GET("/payroll/periods/:id/payrolls", payrollH.GetPeriodPayrolls)
				mgmt.POST("/payroll/periods/generate", middleware.RequireRoles("hr_admin"), payrollH.GeneratePeriod)
				mgmt.PATCH("/payroll/periods/:id/status", middleware.RequireRoles("hr_admin"), payrollH.UpdatePeriodStatus)
			}
		}
	}

	log.Printf("HRIS Go API server listening on :%s", cfg.AppPort)
	if err := router.Run(":" + cfg.AppPort); err != nil {
		log.Fatalf("server failed: %v", err)
	}
}
