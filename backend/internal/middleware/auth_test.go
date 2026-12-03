package middleware

import (
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/gin-gonic/gin"
)

func TestGenerateAndParseToken(t *testing.T) {
	empID := uint64(42)
	token, err := GenerateToken("test-secret", 2, 10, &empID, "hr@company.com", "hr_admin")
	if err != nil {
		t.Fatalf("failed to generate token: %v", err)
	}

	claims, err := ParseToken("test-secret", token)
	if err != nil {
		t.Fatalf("failed to parse token: %v", err)
	}
	if claims.UserID != 10 || claims.Role != "hr_admin" || claims.EmployeeID == nil || *claims.EmployeeID != 42 {
		t.Fatalf("unexpected claims: %+v", claims)
	}

	sessToken, err := GenerateSessionToken("test-secret", 2, 10, &empID, "hr@company.com", "hr_admin", "sess-abc-123")
	if err != nil {
		t.Fatalf("failed to generate session token: %v", err)
	}
	sessClaims, err := ParseToken("test-secret", sessToken)
	if err != nil || sessClaims.SessionID != "sess-abc-123" {
		t.Fatalf("expected session id sess-abc-123, got %+v err=%v", sessClaims, err)
	}
}

func TestAuthAndRoleMiddleware(t *testing.T) {
	gin.SetMode(gin.TestMode)
	r := gin.New()
	r.GET("/admin-only", AuthRequired("test-secret"), RequireRoles("hr_admin"), func(c *gin.Context) {
		c.Status(http.StatusOK)
	})

	// Missing Authorization header -> 401
	req1 := httptest.NewRequest(http.MethodGet, "/admin-only", nil)
	w1 := httptest.NewRecorder()
	r.ServeHTTP(w1, req1)
	if w1.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401, got %d", w1.Code)
	}

	// Employee token on HR admin endpoint -> 403
	empToken, _ := GenerateToken("test-secret", 1, 2, nil, "staff@company.com", "employee")
	req2 := httptest.NewRequest(http.MethodGet, "/admin-only", nil)
	req2.Header.Set("Authorization", "Bearer "+empToken)
	w2 := httptest.NewRecorder()
	r.ServeHTTP(w2, req2)
	if w2.Code != http.StatusForbidden {
		t.Fatalf("expected 403, got %d", w2.Code)
	}

	// HR admin token -> 200
	hrToken, _ := GenerateToken("test-secret", 1, 1, nil, "hr@company.com", "hr_admin")
	req3 := httptest.NewRequest(http.MethodGet, "/admin-only", nil)
	req3.Header.Set("Authorization", "Bearer "+hrToken)
	w3 := httptest.NewRecorder()
	r.ServeHTTP(w3, req3)
	if w3.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", w3.Code)
	}
}

func TestEmployeeScopeRestrictions(t *testing.T) {
	gin.SetMode(gin.TestMode)
	r := gin.New()
	protected := r.Group("/api/v1")
	protected.Use(AuthRequired("test-secret"))
	{
		protected.GET("/attendances", func(c *gin.Context) { c.Status(http.StatusOK) })
		protected.GET("/leaves", func(c *gin.Context) { c.Status(http.StatusOK) })

		mgmt := protected.Group("")
		mgmt.Use(RequireRoles("hr_admin", "manager"))
		{
			mgmt.GET("/dashboard/summary", func(c *gin.Context) { c.Status(http.StatusOK) })
			mgmt.GET("/employees", func(c *gin.Context) { c.Status(http.StatusOK) })
			mgmt.GET("/approvals", func(c *gin.Context) { c.Status(http.StatusOK) })
			mgmt.GET("/payroll/periods", func(c *gin.Context) { c.Status(http.StatusOK) })
		}
	}

	empToken, _ := GenerateToken("test-secret", 1, 3, nil, "employee@hris.local", "employee")
	mgrToken, _ := GenerateToken("test-secret", 1, 2, nil, "manager@hris.local", "manager")

	for _, path := range []string{"/api/v1/attendances", "/api/v1/leaves"} {
		req := httptest.NewRequest(http.MethodGet, path, nil)
		req.Header.Set("Authorization", "Bearer "+empToken)
		w := httptest.NewRecorder()
		r.ServeHTTP(w, req)
		if w.Code != http.StatusOK {
			t.Fatalf("employee should access %s, got %d", path, w.Code)
		}
	}

	for _, path := range []string{"/api/v1/dashboard/summary", "/api/v1/employees", "/api/v1/approvals", "/api/v1/payroll/periods"} {
		reqEmp := httptest.NewRequest(http.MethodGet, path, nil)
		reqEmp.Header.Set("Authorization", "Bearer "+empToken)
		wEmp := httptest.NewRecorder()
		r.ServeHTTP(wEmp, reqEmp)
		if wEmp.Code != http.StatusForbidden {
			t.Fatalf("employee must get 403 on %s, got %d", path, wEmp.Code)
		}

		reqMgr := httptest.NewRequest(http.MethodGet, path, nil)
		reqMgr.Header.Set("Authorization", "Bearer "+mgrToken)
		wMgr := httptest.NewRecorder()
		r.ServeHTTP(wMgr, reqMgr)
		if wMgr.Code != http.StatusOK {
			t.Fatalf("manager should access %s, got %d", path, wMgr.Code)
		}
	}
}
