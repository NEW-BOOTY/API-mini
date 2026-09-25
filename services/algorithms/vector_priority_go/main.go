// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

package main

import (
	"encoding/json"
	"fmt"
	"math"
	"net/http"
	"os"
	"sort"
)

type Task struct {
	ID       string  `json:"id"`
	Urgency  float64 `json:"urgency"`
	Impact   float64 `json:"impact"`
	Effort   float64 `json:"effort"`
	Risk     float64 `json:"risk"`
	Revenue  float64 `json:"revenue"`
	Deadline float64 `json:"deadline_hours"`
}

type Payload struct {
	Tasks []Task `json:"tasks"`
}

type Result struct {
	ID     string  `json:"id"`
	Score  float64 `json:"score"`
	Reason string  `json:"reason"`
}

func licensed(r *http.Request) bool {
	key := r.Header.Get("X-License-Key")
	if key == "" {
		key = os.Getenv("LICENSE_KEY")
	}
	return key == "DEVIN-ROYAL-ENTERPRISE-2026" || key == "JAVA1KIND-MARKETPLACE-DEMO-KEY"
}

func rank(tasks []Task) []Result {
	results := make([]Result, 0, len(tasks))
	for _, t := range tasks {
		effort := math.Max(t.Effort, 1)
		deadlineBoost := 1 / math.Max(t.Deadline/72, 0.25)
		score := (t.Urgency*2.1 + t.Impact*2.7 + t.Risk*1.4 + t.Revenue*1.9 + deadlineBoost*1.6) / math.Sqrt(effort)
		results = append(results, Result{ID: t.ID, Score: math.Round(score*10000) / 10000, Reason: "weighted_impact_risk_revenue_deadline_effort"})
	}
	sort.Slice(results, func(i, j int) bool { return results[i].Score > results[j].Score })
	return results
}

func main() {
	if len(os.Args) > 1 && os.Args[1] == "serve" {
		http.HandleFunc("/v1/vector/priority", func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Content-Type", "application/json")
			if r.Method != "POST" {
				w.WriteHeader(405)
				json.NewEncoder(w).Encode(map[string]string{"error": "method_not_allowed"})
				return
			}
			if !licensed(r) {
				w.WriteHeader(401)
				json.NewEncoder(w).Encode(map[string]string{"error": "missing_or_invalid_license_key"})
				return
			}
			var p Payload
			if err := json.NewDecoder(r.Body).Decode(&p); err != nil {
				w.WriteHeader(400)
				json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
				return
			}
			json.NewEncoder(w).Encode(map[string]interface{}{"algorithm": "VectorPriority", "ranking": rank(p.Tasks)})
		})
		fmt.Println("VectorPriority API listening on http://127.0.0.1:8102/v1/vector/priority")
		http.ListenAndServe("127.0.0.1:8102", nil)
		return
	}
	var p Payload
	if err := json.NewDecoder(os.Stdin).Decode(&p); err != nil {
		panic(err)
	}
	json.NewEncoder(os.Stdout).Encode(map[string]interface{}{"algorithm": "VectorPriority", "ranking": rank(p.Tasks)})
}

// End of file. © 2026 Devin B. Royal. All rights reserved.
