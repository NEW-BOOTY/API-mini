// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

package main

import (
	"encoding/json"
	"io/ioutil"
	"log"
	"net/http"
	"os"
	"strings"
)

func checkLicense(w http.ResponseWriter, r *http.Request) bool {
	key := r.Header.Get("License-Key")
	if key == "" {
		key = os.Getenv("LICENSE_KEY")
	}
	if key == "" {
		http.Error(w, `{"error":"Missing LICENSE_KEY"}`, 403)
		return false
	}
	licenseFile := os.Getenv("SUITE_ROOT")
	if licenseFile == "" {
		licenseFile = "."
	}
	licenseFile += "/config/license.key"
	data, err := ioutil.ReadFile(licenseFile)
	if err != nil {
		http.Error(w, `{"error":"License file not found"}`, 500)
		return false
	}
	if strings.TrimSpace(string(data)) != key {
		http.Error(w, `{"error":"Invalid license key"}`, 403)
		return false
	}
	return true
}

func healthHandler(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	w.Write([]byte(`{"status":"healthy"}`))
}

func recommendHandler(w http.ResponseWriter, r *http.Request) {
	if !checkLicense(w, r) {
		return
	}
	body, err := ioutil.ReadAll(r.Body)
	if err != nil {
		http.Error(w, `{"error":"invalid body"}`, 400)
		return
	}
	var input struct {
		Ratings   []Rating `json:"ratings"`
		TargetUser string  `json:"target_user"`
		TopN      int      `json:"top_n"`
	}
	if err := json.Unmarshal(body, &input); err != nil {
		http.Error(w, `{"error":"invalid JSON"}`, 400)
		return
	}
	if input.TopN <= 0 {
		input.TopN = 5
	}
	result := Recommend(input.Ratings, input.TargetUser, input.TopN)
	resp, _ := json.Marshal(result)
	w.Header().Set("Content-Type", "application/json")
	w.Write(resp)
}

func main() {
	http.HandleFunc("/health", healthHandler)
	http.HandleFunc("/recommend", recommendHandler)
	port := os.Getenv("PORT")
	if port == "" {
		port = "5003"
	}
	log.Printf("Recommender API listening on :%s\n", port)
	log.Fatal(http.ListenAndServe(":"+port, nil))
}

// End of file. © 2026 Devin B. Royal. All rights reserved.
