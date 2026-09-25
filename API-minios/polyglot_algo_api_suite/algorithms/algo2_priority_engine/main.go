// Copyright (c) 2026 Devin B. Royal. All rights reserved. Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited. Proprietary and confidential.
package main

import (
	"encoding/json"
	"flag"
	"fmt"
	"os"
	"sort"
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

func prioritize(tasks []Task) []Task {
	for i := range tasks {
		tasks[i].Score = calcScore(tasks[i])
	}
	sort.Slice(tasks, func(i, j int) bool { return tasks[i].Score > tasks[j].Score })
	return tasks
}

func main() {
	file := flag.String("input", "", "JSON file with tasks array")
	flag.Parse()
	if *file == "" {
		fmt.Fprintln(os.Stderr, "Usage: go run main.go -input tasks.json")
		os.Exit(1)
	}
	data, err := os.ReadFile(*file)
	if err != nil {
		fmt.Fprintf(os.Stderr, "error reading file: %v\n", err)
		os.Exit(1)
	}
	var tasks []Task
	if err := json.Unmarshal(data, &tasks); err != nil {
		fmt.Fprintf(os.Stderr, "error parsing JSON: %v\n", err)
		os.Exit(1)
	}
	result := prioritize(tasks)
	out, err := json.MarshalIndent(result, "", " ")
	if err != nil {
		fmt.Fprintf(os.Stderr, "error serializing output: %v\n", err)
		os.Exit(1)
	}
	fmt.Println(string(out))
}
// End of file. © 2026 Devin B. Royal. All rights reserved.
