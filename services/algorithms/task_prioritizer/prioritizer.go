// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

package main

import (
	"encoding/json"
	"fmt"
	"os"
	"sort"
	"time"
)

type Task struct {
	ID          string  `json:"id"`
	Urgency     float64 `json:"urgency"`
	Importance  float64 `json:"importance"`
	Effort      float64 `json:"effort"`
}

type PriorityResult struct {
	Prioritized []Task `json:"prioritized"`
	ScoreMap    map[string]float64 `json:"score_map"`
}

func prioritize(tasks []Task) PriorityResult {
	for i := range tasks {
		score := (tasks[i].Urgency*0.4 + tasks[i].Importance*0.4) / (tasks[i].Effort + 0.1)
		tasks[i] = Task{ID: tasks[i].ID, Urgency: tasks[i].Urgency, Importance: tasks[i].Importance, Effort: score}
	}
	sort.Slice(tasks, func(i, j int) bool {
		return tasks[i].Effort > tasks[j].Effort
	})
	scoreMap := make(map[string]float64)
	for _, t := range tasks {
		scoreMap[t.ID] = t.Effort
	}
	return PriorityResult{Prioritized: tasks, ScoreMap: scoreMap}
}

func main() {
	var tasks []Task
	json.NewDecoder(os.Stdin).Decode(&tasks)
	result := prioritize(tasks)
	json.NewEncoder(os.Stdout).Encode(result)
}
End of file. © 2026 Devin B. Royal. All rights reserved.
