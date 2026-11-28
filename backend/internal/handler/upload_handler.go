package handler

import (
	"crypto/rand"
	"encoding/hex"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
)

const maxUploadBytes = 5 << 20 // 5 MB

var allowedUploadExt = map[string]bool{
	".jpg":  true,
	".jpeg": true,
	".png":  true,
	".webp": true,
	".pdf":  true,
}

type UploadHandler struct {
	uploadDir string
}

func NewUploadHandler(uploadDir string) *UploadHandler {
	return &UploadHandler{uploadDir: uploadDir}
}

func (h *UploadHandler) Upload(c *gin.Context) {
	c.Request.Body = http.MaxBytesReader(c.Writer, c.Request.Body, maxUploadBytes+1024)

	fileHeader, err := c.FormFile("file")
	if err != nil {
		Fail(c, http.StatusBadRequest, "file upload is required (max 5 MB)")
		return
	}
	if fileHeader.Size > maxUploadBytes {
		Fail(c, http.StatusBadRequest, "file size exceeds 5 MB limit")
		return
	}

	ext := strings.ToLower(filepath.Ext(fileHeader.Filename))
	if !allowedUploadExt[ext] {
		Fail(c, http.StatusBadRequest, "unsupported file type; allowed: jpg, jpeg, png, webp, pdf")
		return
	}

	f, err := fileHeader.Open()
	if err != nil {
		Fail(c, http.StatusBadRequest, "failed to read uploaded file")
		return
	}
	defer f.Close()

	buf := make([]byte, 512)
	n, _ := f.Read(buf)
	contentType := http.DetectContentType(buf[:n])
	if !isAllowedMime(contentType) {
		Fail(c, http.StatusBadRequest, "invalid file content type: "+contentType)
		return
	}

	if err := os.MkdirAll(h.uploadDir, 0o755); err != nil {
		Fail(c, http.StatusInternalServerError, "failed to prepare upload storage")
		return
	}

	randBytes := make([]byte, 8)
	_, _ = rand.Read(randBytes)
	safeName := time.Now().Format("20060102150405") + "_" + hex.EncodeToString(randBytes) + ext
	dstPath := filepath.Join(h.uploadDir, safeName)

	if err := c.SaveUploadedFile(fileHeader, dstPath); err != nil {
		Fail(c, http.StatusInternalServerError, "failed to store uploaded file")
		return
	}

	Created(c, "file uploaded", gin.H{
		"url":      "/uploads/" + safeName,
		"filename": fileHeader.Filename,
		"size":     fileHeader.Size,
	})
}

func isAllowedMime(mime string) bool {
	return strings.HasPrefix(mime, "image/jpeg") ||
		strings.HasPrefix(mime, "image/png") ||
		strings.HasPrefix(mime, "image/webp") ||
		strings.HasPrefix(mime, "application/pdf")
}
