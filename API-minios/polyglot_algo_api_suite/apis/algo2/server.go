// Copyright (c) 2026 Devin B. Royal. All rights reserved. Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited. Proprietary and confidential.
package main

import (
	"encoding/json"
	"net/http"
	"os"
	"strings"
)

type Task struct {
	ID string `json:"id"`
	Impact float64 `json:"impact"`
	Urgency float64 `json:"urgency"`
	Effort float64 `json:"effort"`
	Confidence float64 `json:"confidence"`
	Score float64 `json:"score,omitempty"`
}

func calcScore(t Task) float64 {
	if t.Effort == 0 { t.Effort = 0.1 }
	return (t.Impact * t.Urgency * t.Confidence) / t.Effort
}

func checkLicense(r *http.Request) bool {
	key := r.Header.Get("X-License-Key")
	valid := strings.Split(os.Getenv("LICENSE_KEY"), ",")
	for _, v := range valid {
		if key == v { return true }
	}
	return false
}

func handler(w http.ResponseWriter, r *http.Request) {
	if!checkLicense(r) {
		http.Error(w, `{"error":"Invalid or missing LICENSE_KEY"}`, 401)
		return
	}
	var tasks []Task
	json.NewDecoder(r.Body).Decode(&tasks)
	for i := range tasks {
		tasks[i].Score = calcScore(tasks[i])
	}
	json.NewEncoder(w).Encode(tasks)
}

func main() {
	http.HandleFunc("/prioritize", handler)
	http.ListenAndServe(":8002", nil)
}
// End of file. © 2026 Devin B. Royal. All rights reserved.
