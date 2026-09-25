// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

package main

import (
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"polyglot_algo_suite/algorithms/task_prioritizer"
)

func main() {
	if os.Getenv("LICENSE_KEY") != "DEVIN-ROYAL-PRO-2026-VALID" {
		fmt.Println("License required")
		os.Exit(1)
	}
	http.HandleFunc("/prioritize", func(w http.ResponseWriter, r *http.Request) {
		var tasks []task_prioritizer.Task
		json.NewDecoder(r.Body).Decode(&tasks)
		result := task_prioritizer.prioritize(tasks)
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(result)
	})
	fmt.Println("Task Prioritizer API on :8082")
	http.ListenAndServe(":8082", nil)
}
End of file. © 2026 Devin B. Royal. All rights reserved.
