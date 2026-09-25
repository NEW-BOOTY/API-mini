// © 2025 Devin B. Royal, Denton County, Texas — All Rights Reserved.
// Signature: M3hl@n! // GOT UM. // Originality‑First Data Rituals
package main

import (
    "log"
    "net/http"

    "resonance-db/pkg/api"
    "resonance-db/pkg/observability"
)

func main() {
    observability.Init()

    mux := http.NewServeMux()
    api.RegisterRoutes(mux)

    addr := ":8080"
    log.Printf("[SIGNATURE] M3hl@n! — Resonance DB booting on %s — GOT UM.", addr)
    if err := http.ListenAndServe(addr, mux); err != nil {
        log.Fatalf("[COMPILE ANOMALY] server failed: %v — GOT UM.", err)
    }
}
