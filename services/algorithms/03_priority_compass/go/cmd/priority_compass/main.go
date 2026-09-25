// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

package main

import (
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"math"
	"os"
	"sort"
	"strings"
	"time"
)

type Task struct {
	ID        string   `json:"id"`
	Title     string   `json:"title"`
	Urgency   float64  `json:"urgency"`
	Impact    float64  `json:"impact"`
	Effort    float64  `json:"effort"`
	Due       string   `json:"due"`
	Created   string   `json:"created"`
	Blocked   bool     `json:"blocked"`
	Tags      []string `json:"tags"`
	Copyright string   `json:"_copyright,omitempty"`
	Footer    string   `json:"_footer,omitempty"`
}

type RankedTask struct {
	Task          Task     `json:"task"`
	Score         float64  `json:"score"`
	Reasons       []string `json:"reasons"`
	DaysUntilDue  int      `json:"days_until_due"`
	AgeInDays     int      `json:"age_in_days"`
	BlockedFactor float64  `json:"blocked_factor"`
}

func clamp(v, lo, hi float64) float64 {
	if v < lo { return lo }
	if v > hi { return hi }
	return v
}

func parseDate(value string, fallback time.Time) time.Time {
	if value == "" { return fallback }
	if t, err := time.Parse("2006-01-02", value); err == nil { return t }
	if t, err := time.Parse(time.RFC3339, value); err == nil { return t }
	return fallback
}

func scoreTask(task Task, now time.Time) RankedTask {
	reasons := []string{}
	effort := math.Max(task.Effort, 1.0)
	urgency := clamp(task.Urgency, 0, 10)
	impact := clamp(task.Impact, 0, 10)
	due := parseDate(task.Due, now.AddDate(0, 0, 365))
	created := parseDate(task.Created, now)
	daysUntilDue := int(math.Ceil(due.Sub(now).Hours() / 24.0))
	ageDays := int(math.Max(0, now.Sub(created).Hours()/24.0))

	deadlineBoost := 0.0
	if daysUntilDue < 0 {
		deadlineBoost = 18.0
		reasons = append(reasons, "overdue")
	} else if daysUntilDue <= 1 {
		deadlineBoost = 15.0
		reasons = append(reasons, "due within 24 hours")
	} else if daysUntilDue <= 7 {
		deadlineBoost = 10.0 - float64(daysUntilDue)
		reasons = append(reasons, "near deadline")
	}

	agingBoost := math.Min(8.0, math.Log1p(float64(ageDays))*2.0)
	leverage := (impact * impact) / effort
	securityRevenueBoost := 0.0
	for _, tag := range task.Tags {
		switch strings.ToLower(tag) {
		case "security":
			securityRevenueBoost += 5.0
			reasons = append(reasons, "security-sensitive")
		case "revenue":
			securityRevenueBoost += 5.0
			reasons = append(reasons, "revenue-sensitive")
		case "production":
			securityRevenueBoost += 3.0
			reasons = append(reasons, "production impact")
		}
	}

	blockedFactor := 1.0
	if task.Blocked {
		blockedFactor = 0.35
		reasons = append(reasons, "blocked")
	}

	score := ((urgency * 4.0) + (leverage * 3.0) + deadlineBoost + agingBoost + securityRevenueBoost) * blockedFactor
	return RankedTask{Task: task, Score: math.Round(score*100) / 100, Reasons: reasons, DaysUntilDue: daysUntilDue, AgeInDays: ageDays, BlockedFactor: blockedFactor}
}

func readTasks(path string) ([]Task, error) {
	data, err := os.ReadFile(path)
	if err != nil { return nil, err }
	var tasks []Task
	if err := json.Unmarshal(data, &tasks); err != nil { return nil, err }
	filtered := make([]Task, 0, len(tasks))
	for _, task := range tasks {
		if task.ID == "" || task.Title == "" { continue }
		filtered = append(filtered, task)
	}
	if len(filtered) == 0 { return nil, errors.New("no valid tasks found") }
	return filtered, nil
}

func main() {
	input := flag.String("input", "", "JSON task file")
	format := flag.String("format", "json", "json or table")
	nowString := flag.String("now", time.Now().Format("2006-01-02"), "scoring date YYYY-MM-DD")
	flag.Parse()

	if *input == "" {
		fmt.Fprintln(os.Stderr, "--input is required")
		os.Exit(2)
	}
	now := parseDate(*nowString, time.Now())
	tasks, err := readTasks(*input)
	if err != nil {
		fmt.Fprintf(os.Stderr, "PriorityCompass error: %v\n", err)
		os.Exit(1)
	}
	ranked := make([]RankedTask, 0, len(tasks))
	for _, task := range tasks { ranked = append(ranked, scoreTask(task, now)) }
	sort.SliceStable(ranked, func(i, j int) bool { return ranked[i].Score > ranked[j].Score })

	if *format == "table" {
		fmt.Println("rank\tscore\tid\ttitle\treasons")
		for i, item := range ranked {
			fmt.Printf("%d\t%.2f\t%s\t%s\t%s\n", i+1, item.Score, item.Task.ID, item.Task.Title, strings.Join(item.Reasons, "; "))
		}
		return
	}
	payload := map[string]any{"algorithm": "PriorityCompass", "ranked_tasks": ranked}
	encoder := json.NewEncoder(os.Stdout)
	encoder.SetIndent("", "  ")
	if err := encoder.Encode(payload); err != nil {
		fmt.Fprintf(os.Stderr, "PriorityCompass encode error: %v\n", err)
		os.Exit(1)
	}
}

// End of file. © 2026 Devin B. Royal. All rights reserved.
