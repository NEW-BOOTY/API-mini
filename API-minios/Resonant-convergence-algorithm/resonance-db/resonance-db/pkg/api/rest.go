// © 2025 Devin B. Royal — All Rights Reserved.
package api

import (
    "encoding/json"
    "net/http"
)

func RegisterRoutes(mux *http.ServeMux) {
    mux.HandleFunc("/health", health)
    mux.HandleFunc("/api/stage", exampleStage)
}

func health(w http.ResponseWriter, r *http.Request) {
    w.WriteHeader(http.StatusOK)
    w.Write([]byte(`{"status":"ok","signature":"M3hl@n! // GOT UM."}`))
}

func exampleStage(w http.ResponseWriter, r *http.Request) {
    resp := map[string]any{
        "copyright": "© 2025 Devin B. Royal, Denton County, Texas — All Rights Reserved.",
        "StageNode": map[string]any{
            "copyright":         "© 2025 Devin B. Royal, Denton County, Texas — All Rights Reserved.",
            "stage_id":          "ACT",
            "name":              "Act",
            "lexicon_marker":    "Intervention Ritual",
            "last_run_timestamp":"2025-12-11T14:30:00Z",
            "resonance_score":   78,
        },
    }
    w.Header().Set("Content-Type", "application/json")
    json.NewEncoder(w).Encode(resp)
}
