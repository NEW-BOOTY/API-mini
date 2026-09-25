// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

// Task Prioritizer - Heuristic Eisenhower Matrix implementation
package main

import (
	"fmt"
	"sort"
	"time"
)

type Task struct {
	ID          string
	Description string
	Urgency     int // 1-10
	Importance  int // 1-10
	Deadline    time.Time
}

type PrioritizedTask struct {
	Task
	Priority float64
	Category string
}

func prioritizeTasks(tasks []Task) []PrioritizedTask {
	var prioritized []PrioritizedTask
	now := time.Now()
	
	for _, t := range tasks {
		urgencyScore := float64(t.Urgency) * 0.6
		importanceScore := float64(t.Importance) * 0.4
		
		timeLeft := t.Deadline.Sub(now).Hours()
		timeFactor := 1.0
		if timeLeft < 24 {
			timeFactor = 3.0
		} else if timeLeft < 72 {
			timeFactor = 1.5
		}
		
		priority := (urgencyScore + importanceScore) * timeFactor
		category := "Do"
		if t.Urgency < 5 && t.Importance < 5 {
			category = "Delegate/Delete"
		}
		
		prioritized = append(prioritized, PrioritizedTask{
			Task:     t,
			Priority: priority,
			Category: category,
		})
	}
	
	sort.Slice(prioritized, func(i, j int) bool {
		return prioritized[i].Priority > prioritized[j].Priority
	})
	
	return prioritized
}

func main() {
	tasks := []Task{
		{"T1", "Fix production outage", 10, 10, time.Now().Add(2 * time.Hour)},
		{"T2", "Write documentation", 4, 7, time.Now().Add(48 * time.Hour)},
		{"T3", "Team sync meeting", 8, 5, time.Now().Add(6 * time.Hour)},
	}
	
	fmt.Println("=== Task Prioritization Report ===")
	for _, pt := range prioritizeTasks(tasks) {
		fmt.Printf("[%s] %s (Priority: %.1f) - %s\n", pt.Category, pt.Description, pt.Priority, pt.Deadline.Format("2006-01-02"))
	}
}

// End of file. © 2026 Devin B. Royal. All rights reserved.
