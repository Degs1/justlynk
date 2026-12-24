package httpapi

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestFindBuiltInTemplate(t *testing.T) {
	tpl, ok := FindBuiltInTemplate("tpl_greenhouse")
	if !ok {
		t.Fatal("expected tpl_greenhouse to exist")
	}
	if tpl.Name != "Smart Greenhouse Kit" {
		t.Fatalf("unexpected name: %q", tpl.Name)
	}
	if len(tpl.Variables) == 0 || len(tpl.Widgets) == 0 {
		t.Fatal("expected template to include variables and widgets")
	}

	if _, ok := FindBuiltInTemplate("tpl_does_not_exist"); ok {
		t.Fatal("expected unknown template id to return false")
	}
}

func TestTemplatesHandleListFilters(t *testing.T) {
	h := NewTemplatesHandlers()

	t.Run("all", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/api/v1/templates", nil)
		rec := httptest.NewRecorder()
		h.HandleList(rec, req)
		if rec.Code != http.StatusOK {
			t.Fatalf("status = %d, want 200", rec.Code)
		}
		var body struct {
			Templates []ServerTemplate `json:"templates"`
		}
		if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
			t.Fatalf("decode error: %v", err)
		}
		if len(body.Templates) != 5 {
			t.Fatalf("got %d templates, want 5", len(body.Templates))
		}
	})

	t.Run("category_smart_home", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/api/v1/templates?category=Smart%20Home", nil)
		rec := httptest.NewRecorder()
		h.HandleList(rec, req)
		var body struct {
			Templates []ServerTemplate `json:"templates"`
		}
		if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
			t.Fatalf("decode error: %v", err)
		}
		if len(body.Templates) != 2 {
			t.Fatalf("got %d Smart Home templates, want 2", len(body.Templates))
		}
	})

	t.Run("search_q_rover", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/api/v1/templates?q=rover", nil)
		rec := httptest.NewRecorder()
		h.HandleList(rec, req)
		var body struct {
			Templates []ServerTemplate `json:"templates"`
		}
		if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
			t.Fatalf("decode error: %v", err)
		}
		if len(body.Templates) != 1 || body.Templates[0].ID != "tpl_rc_rover" {
			t.Fatalf("unexpected search result: %+v", body.Templates)
		}
	})
}
