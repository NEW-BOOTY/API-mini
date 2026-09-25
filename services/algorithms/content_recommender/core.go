// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

package main

import (
	"math"
	"sort"
)

type Rating struct {
	User  string  `json:"user"`
	Item  string  `json:"item"`
	Score float64 `json:"score"`
}

func cosineSimilarity(a, b map[string]float64) float64 {
	dot, normA, normB := 0.0, 0.0, 0.0
	for k, v := range a {
		if val, ok := b[k]; ok {
			dot += v * val
		}
		normA += v * v
	}
	for _, v := range b {
		normB += v * v
	}
	if normA == 0 || normB == 0 {
		return 0
	}
	return dot / (math.Sqrt(normA) * math.Sqrt(normB))
}

func Recommend(ratings []Rating, targetUser string, topN int) []struct {
	Item  string  `json:"item"`
	Score float64 `json:"score"`
} {
	userItems := make(map[string]map[string]float64)
	for _, r := range ratings {
		if userItems[r.User] == nil {
			userItems[r.User] = make(map[string]float64)
		}
		userItems[r.User][r.Item] = r.Score
	}

	targetRatings, ok := userItems[targetUser]
	if !ok {
		return nil
	}

	type neighborSim struct {
		user string
		sim  float64
	}
	var neighbors []neighborSim
	for user, items := range userItems {
		if user == targetUser {
			continue
		}
		sim := cosineSimilarity(targetRatings, items)
		if sim > 0 {
			neighbors = append(neighbors, neighborSim{user, sim})
		}
	}
	sort.Slice(neighbors, func(i, j int) bool {
		return neighbors[i].sim > neighbors[j].sim
	})

	predictions := make(map[string]float64)
	for _, nb := range neighbors {
		neighborItems := userItems[nb.user]
		for item, score := range neighborItems {
			if _, seen := targetRatings[item]; seen {
				continue
			}
			predictions[item] += nb.sim * score
		}
	}

	type pred struct {
		Item  string
		Score float64
	}
	var predList []pred
	for item, score := range predictions {
		predList = append(predList, pred{item, score})
	}
	sort.Slice(predList, func(i, j int) bool {
		return predList[i].Score > predList[j].Score
	})

	var results []struct {
		Item  string  `json:"item"`
		Score float64 `json:"score"`
	}
	for i := 0; i < topN && i < len(predList); i++ {
		results = append(results, struct {
			Item  string  `json:"item"`
			Score float64 `json:"score"`
		}{predList[i].Item, math.Round(predList[i].Score*100) / 100})
	}
	return results
}

// End of file. © 2026 Devin B. Royal. All rights reserved.
