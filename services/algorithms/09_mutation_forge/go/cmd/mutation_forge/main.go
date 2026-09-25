// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

/*
MutationForge — Algorithm fusion and scoring synthesis engine.

Reads a signal envelope produced by AlgorithmWeaver and performs three operations:

  1. INJECTION: Extracts the scoring logic signature from each observed algorithm
     (weights, thresholds, heuristics) and represents them as a numeric genome.

  2. FUSION: Blends genomes using a hill-climbing optimizer guided by the
     cross-algorithm variance signal. Algorithms with higher signal richness
     contribute more weight to the fused genome.

  3. PROPAGATION (embedded ImpactRadar): Builds a dependency graph of which
     genome dimensions influence which others, then runs BFS to find the
     highest-impact mutation paths — mirrors ImpactRadar's BFS logic exactly.

Output: A fused genome JSON that GenesisMind uses as a blueprint for synthesis.

Usage:
  mutation_forge --envelope envelope.json [--output genome.json] [--iterations 300]
*/

package main

import (
	"encoding/json"
	"flag"
	"fmt"
	"math"
	"math/rand"
	"os"
	"sort"
	"strings"
	"time"
)

// ---------------------------------------------------------------------------
// Signal envelope types (subset of AlgorithmWeaver output)
// ---------------------------------------------------------------------------

type FusedSignals struct {
	MeanScore           float64  `json:"mean_score"`
	MaxScore            float64  `json:"max_score"`
	ScoreCount          int      `json:"score_count"`
	MeanRPS             float64  `json:"mean_rps"`
	MaxAnomaly          float64  `json:"max_anomaly"`
	TopReasons          []string `json:"top_reasons"`
	ImpactNodes         []string `json:"impact_nodes"`
	RecommendationItems []string `json:"recommendation_items"`
	SignalRichness      int      `json:"signal_richness"`
}

type ScoreProfile struct {
	Mean  float64 `json:"mean"`
	Max   float64 `json:"max"`
	Count int     `json:"count"`
}

type GenesisSeed struct {
	AlgorithmsObserved []string                `json:"algorithms_observed"`
	ScoresByAlgorithm  map[string]ScoreProfile `json:"scores_by_algorithm"`
	CrossAlgoVariance  float64                 `json:"cross_algo_variance"`
	MeanLatencyMs      float64                 `json:"mean_latency_ms"`
	SignalRichness     int                     `json:"signal_richness"`
	TopReasons         []string                `json:"top_reasons"`
	MutationPressure   float64                 `json:"mutation_pressure"`
	ReadyForGenesis    bool                    `json:"ready_for_genesis"`
}

type Envelope struct {
	PipelineID     string                 `json:"pipeline_id"`
	GeneratedAt    string                 `json:"generated_at"`
	StagesRun      int                    `json:"stages_run"`
	StagesOk       int                    `json:"stages_ok"`
	TotalLatencyMs float64                `json:"total_latency_ms"`
	FusedSignals   FusedSignals           `json:"fused_signals"`
	GenesisSeed    GenesisSeed            `json:"genesis_seed"`
	StageOutputs   map[string]interface{} `json:"stage_outputs"`
}

// ---------------------------------------------------------------------------
// Algorithm genome
// Each dimension maps to a scoring axis present across the 7 core algorithms.
// ---------------------------------------------------------------------------

var genomeKeys = []string{
	"urgency_weight",    // PriorityCompass: urgency multiplier
	"impact_weight",     // PriorityCompass: impact/effort leverage
	"effort_penalty",    // PriorityCompass: effort cost divisor
	"deadline_boost",    // PriorityCompass: deadline proximity bonus
	"aging_boost",       // PriorityCompass: age-based priority lift
	"error_pressure",    // BackpressureOracle: error EWMA weight
	"latency_pressure",  // BackpressureOracle: latency EWMA weight
	"similarity_alpha",  // RecoWeaver: cosine similarity contribution
	"popularity_alpha",  // RecoWeaver: popularity fallback weight
	"severity_weight",   // SentinelLogLens: severity multiplier
	"rarity_weight",     // SentinelLogLens: rarity multiplier
	"propagation_decay", // ImpactRadar: BFS distance decay
	"signal_richness",   // normalized richness from observed output
}

type AlgoGenome struct {
	Name   string
	Values []float64 // aligned to genomeKeys
}

func (g AlgoGenome) get(key string) float64 {
	for i, k := range genomeKeys {
		if k == key && i < len(g.Values) {
			return g.Values[i]
		}
	}
	return 0
}

// coreGenomes encodes the known scoring heuristics of each of the 7 algorithms.
func coreGenomes() map[string]AlgoGenome {
	make13 := func(vals ...float64) []float64 {
		v := make([]float64, 13)
		copy(v, vals)
		return v
	}
	return map[string]AlgoGenome{
		// urgency impact effort deadline aging errP latP simA popA sevW rarW propD richness
		"sentinel_loglens":    {Name: "sentinel_loglens", Values: make13(0, 0, 0, 0, 0, 0, 0, 0, 0, 0.70, 3.0, 0, 0.60)},
		"backpressure_oracle": {Name: "backpressure_oracle", Values: make13(0, 0, 0, 0, 0, 0.70, 0.30, 0, 0, 0, 0, 0, 0.70)},
		"priority_compass":    {Name: "priority_compass", Values: make13(4.0, 3.0, 1.0, 18.0, 8.0, 0, 0, 0, 0, 0, 0, 0, 0.80)},
		"reco_weaver":         {Name: "reco_weaver", Values: make13(0, 0, 0, 0, 0, 0, 0, 1.0, 0.35, 0, 0, 0, 0.75)},
		"stream_guardian":     {Name: "stream_guardian", Values: make13(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.50)},
		"backup_horizon":      {Name: "backup_horizon", Values: make13(1.5, 2.0, 0.5, 5.0, 3.0, 0, 0, 0, 0, 0, 0, 0, 0.65)},
		"impact_radar":        {Name: "impact_radar", Values: make13(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1.0, 0.70)},
	}
}

// ---------------------------------------------------------------------------
// Embedded RecoWeaver: collaborative genome selection
// Mirrors cosine-similarity CF from algorithm 04 to pick which genomes
// contribute most to the fusion based on observed signal profiles.
// ---------------------------------------------------------------------------

func cosine(a, b []float64) float64 {
	if len(a) != len(b) {
		return 0
	}
	var dot, na, nb float64
	for i := range a {
		dot += a[i] * b[i]
		na += a[i] * a[i]
		nb += b[i] * b[i]
	}
	if na == 0 || nb == 0 {
		return 0
	}
	return dot / (math.Sqrt(na) * math.Sqrt(nb))
}

func selectGenomes(observed []string, profiles map[string]ScoreProfile,
	all map[string]AlgoGenome) []AlgoGenome {

	observedSet := make(map[string]bool)
	for _, n := range observed {
		observedSet[n] = true
	}

	// Build target vector from observed score profiles
	target := make([]float64, 13)
	for name, p := range profiles {
		if g, ok := all[name]; ok {
			weight := math.Log1p(float64(p.Count)) * (p.Mean / math.Max(p.Max, 1.0))
			for i, v := range g.Values {
				if i < 13 {
					target[i] += v * weight
				}
			}
		}
	}

	type entry struct {
		g   AlgoGenome
		sim float64
	}
	var ranked []entry
	for _, g := range all {
		sim := cosine(target, g.Values)
		richness := g.get("signal_richness")
		if observedSet[g.Name] {
			richness *= 1.4
		}
		ranked = append(ranked, entry{g, sim * richness})
	}
	sort.Slice(ranked, func(i, j int) bool { return ranked[i].sim > ranked[j].sim })
	out := make([]AlgoGenome, len(ranked))
	for i, e := range ranked {
		out[i] = e.g
	}
	return out
}

// ---------------------------------------------------------------------------
// Fusion: hill-climbing optimizer
// ---------------------------------------------------------------------------

func fitness(v []float64, sig FusedSignals, seed GenesisSeed) float64 {
	richness := math.Log1p(float64(sig.SignalRichness))
	score := 0.0
	for _, val := range v {
		score += val * richness / float64(len(v))
	}
	if sig.MeanScore > 0 {
		alignment := 1.0 - math.Abs(score-sig.MeanScore)/math.Max(sig.MeanScore, 1.0)
		score += alignment * 2.0
	}
	score += seed.MutationPressure * 3.0
	for _, val := range v {
		if val > 20.0 || val < -5.0 {
			score -= 0.5
		}
	}
	return score
}

func clamp(v, lo, hi float64) float64 {
	if v < lo {
		return lo
	}
	if v > hi {
		return hi
	}
	return v
}

func hillClimb(initial []float64, sig FusedSignals, seed GenesisSeed,
	iters int, rng *rand.Rand) []float64 {

	best := make([]float64, len(initial))
	copy(best, initial)
	bestFit := fitness(best, sig, seed)

	for iter := 0; iter < iters; iter++ {
		temp := 1.0 - float64(iter)/float64(iters)
		step := 0.5 * temp
		candidate := make([]float64, len(best))
		copy(candidate, best)
		n := 1 + rng.Intn(3)
		for m := 0; m < n; m++ {
			idx := rng.Intn(len(candidate))
			delta := (rng.Float64()*2.0 - 1.0) * step
			candidate[idx] = clamp(candidate[idx]+delta, -5.0, 25.0)
		}
		if f := fitness(candidate, sig, seed); f > bestFit {
			copy(best, candidate)
			bestFit = f
		}
	}
	return best
}

// ---------------------------------------------------------------------------
// Embedded ImpactRadar: mutation propagation analysis
// Mirrors BFS from algorithm 07 to find which genome dimensions are most
// affected by the mutations introduced during fusion.
// ---------------------------------------------------------------------------

type ImpactNode struct {
	Name     string  `json:"name"`
	Distance int     `json:"distance"`
	Via      string  `json:"via"`
	Value    float64 `json:"value"`
}

// mutationGraph encodes which genome dimensions influence which others.
// This is the dependency graph that ImpactRadar's BFS traverses.
func mutationGraph() map[string][]string {
	return map[string][]string{
		"urgency_weight":    {"deadline_boost", "aging_boost"},
		"impact_weight":     {"urgency_weight", "effort_penalty"},
		"error_pressure":    {"latency_pressure", "urgency_weight"},
		"latency_pressure":  {"error_pressure"},
		"severity_weight":   {"rarity_weight", "urgency_weight"},
		"rarity_weight":     {"severity_weight"},
		"similarity_alpha":  {"popularity_alpha"},
		"popularity_alpha":  {"similarity_alpha"},
		"propagation_decay": {"impact_weight", "urgency_weight"},
		"signal_richness":   {"urgency_weight", "impact_weight", "error_pressure", "severity_weight"},
	}
}

func propagate(changed []string, graph map[string][]string, fused []float64) []ImpactNode {
	keyIdx := make(map[string]int, len(genomeKeys))
	for i, k := range genomeKeys {
		keyIdx[k] = i
	}
	type qItem struct {
		name string
		dist int
		via  string
	}
	best := make(map[string]ImpactNode)
	queue := []qItem{}
	for _, name := range changed {
		best[name] = ImpactNode{Name: name, Distance: 0, Via: "mutated"}
		queue = append(queue, qItem{name, 0, "mutated"})
	}
	for len(queue) > 0 {
		cur := queue[0]
		queue = queue[1:]
		for _, next := range graph[cur.name] {
			nd := cur.dist + 1
			if ex, ok := best[next]; !ok || nd < ex.Distance {
				best[next] = ImpactNode{Name: next, Distance: nd, Via: cur.name}
				queue = append(queue, qItem{next, nd, cur.name})
			}
		}
	}
	result := make([]ImpactNode, 0, len(best))
	for _, node := range best {
		if idx, ok := keyIdx[node.Name]; ok && idx < len(fused) {
			node.Value = math.Round(fused[idx]*1000) / 1000
		}
		result = append(result, node)
	}
	sort.Slice(result, func(i, j int) bool {
		if result[i].Distance != result[j].Distance {
			return result[i].Distance < result[j].Distance
		}
		return result[i].Name < result[j].Name
	})
	return result
}

// ---------------------------------------------------------------------------
// Synthesis hints — tell GenesisMind what kind of algorithm to generate
// ---------------------------------------------------------------------------

func synthesisHints(genome map[string]float64, sig FusedSignals) []string {
	var hints []string
	if genome["urgency_weight"] > 3.0 {
		hints = append(hints, "prioritize_time_sensitive_scoring")
	}
	if genome["error_pressure"] > 0.5 {
		hints = append(hints, "embed_adaptive_backoff")
	}
	if genome["similarity_alpha"] > 0.5 {
		hints = append(hints, "use_collaborative_filtering")
	}
	if genome["severity_weight"] > 0.5 {
		hints = append(hints, "cluster_by_severity")
	}
	if genome["propagation_decay"] > 0.3 {
		hints = append(hints, "model_dependency_propagation")
	}
	if sig.SignalRichness >= 10 {
		hints = append(hints, "high_signal_richness_enable_deep_fusion")
	}
	if len(sig.TopReasons) > 0 {
		hints = append(hints, "dominant_reason:"+sig.TopReasons[0])
	}
	return hints
}

// ---------------------------------------------------------------------------
// Output type
// ---------------------------------------------------------------------------

type FusedGenome struct {
	Algorithm        string             `json:"algorithm"`
	ForgeID          string             `json:"forge_id"`
	GeneratedAt      string             `json:"generated_at"`
	SourceAlgorithms []string           `json:"source_algorithms"`
	FitnessScore     float64            `json:"fitness_score"`
	Iterations       int                `json:"iterations"`
	Genome           map[string]float64 `json:"genome"`
	MutationImpact   []ImpactNode       `json:"mutation_impact"`
	SynthesisHints   []string           `json:"synthesis_hints"`
	ReadyForGenesis  bool               `json:"ready_for_genesis"`
	MutationPressure float64            `json:"mutation_pressure"`
}

// ---------------------------------------------------------------------------
// main
// ---------------------------------------------------------------------------

func main() {
	envelopePath := flag.String("envelope", "", "AlgorithmWeaver signal envelope JSON (required)")
	outputPath := flag.String("output", "", "Write fused genome to this file (default: stdout)")
	iterations := flag.Int("iterations", 300, "Hill-climbing iterations")
	seedVal := flag.Int64("seed", time.Now().UnixNano(), "Random seed")
	flag.Parse()

	if *envelopePath == "" {
		fmt.Fprintln(os.Stderr, "MutationForge: --envelope is required")
		os.Exit(2)
	}

	data, err := os.ReadFile(*envelopePath)
	if err != nil {
		fmt.Fprintf(os.Stderr, "MutationForge: cannot read envelope: %v\n", err)
		os.Exit(1)
	}
	var env Envelope
	if err := json.Unmarshal(data, &env); err != nil {
		fmt.Fprintf(os.Stderr, "MutationForge: invalid envelope JSON: %v\n", err)
		os.Exit(1)
	}

	rng := rand.New(rand.NewSource(*seedVal))
	cores := coreGenomes()

	// Select relevant genomes via embedded RecoWeaver CF
	relevant := selectGenomes(env.GenesisSeed.AlgorithmsObserved, env.GenesisSeed.ScoresByAlgorithm, cores)

	// Build initial fused vector as richness-weighted average
	initial := make([]float64, 13)
	totalW := 0.0
	for i, g := range relevant {
		w := g.get("signal_richness") * math.Exp(-float64(i)*0.3)
		for j, v := range g.Values {
			if j < 13 {
				initial[j] += v * w
			}
		}
		totalW += w
	}
	if totalW > 0 {
		for i := range initial {
			initial[i] /= totalW
		}
	}

	// Optimize
	optimized := hillClimb(initial, env.FusedSignals, env.GenesisSeed, *iterations, rng)
	finalFit := fitness(optimized, env.FusedSignals, env.GenesisSeed)

	// Map to named genome
	genomeMap := make(map[string]float64, 13)
	for i, key := range genomeKeys {
		if i < len(optimized) {
			genomeMap[key] = math.Round(optimized[i]*10000) / 10000
		}
	}

	// Find mutation hotspots
	var changed []string
	for i, key := range genomeKeys {
		if i < len(initial) && math.Abs(optimized[i]-initial[i]) > 0.1 {
			changed = append(changed, key)
		}
	}

	impacts := propagate(changed, mutationGraph(), optimized)
	hints := synthesisHints(genomeMap, env.FusedSignals)

	// Deduplicated source list
	seen := make(map[string]bool)
	var sources []string
	for _, g := range relevant {
		if !seen[g.Name] {
			sources = append(sources, g.Name)
			seen[g.Name] = true
		}
	}

	result := FusedGenome{
		Algorithm:        "MutationForge",
		ForgeID:          fmt.Sprintf("forge_%d", time.Now().UnixNano()),
		GeneratedAt:      time.Now().UTC().Format(time.RFC3339),
		SourceAlgorithms: sources,
		FitnessScore:     math.Round(finalFit*10000) / 10000,
		Iterations:       *iterations,
		Genome:           genomeMap,
		MutationImpact:   impacts,
		SynthesisHints:   hints,
		ReadyForGenesis:  env.GenesisSeed.ReadyForGenesis && len(hints) >= 2,
		MutationPressure: env.GenesisSeed.MutationPressure,
	}

	out, _ := json.MarshalIndent(result, "", "  ")
	if *outputPath != "" {
		if err := os.WriteFile(*outputPath, out, 0644); err != nil {
			fmt.Fprintf(os.Stderr, "MutationForge: write error: %v\n", err)
			os.Exit(1)
		}
	} else {
		fmt.Println(string(out))
	}

	n := len(sources)
	if n > 3 {
		n = 3
	}
	fmt.Fprintf(os.Stderr, "MutationForge: fitness=%.4f  sources=%s  hints=%s  genesis=%v\n",
		finalFit,
		strings.Join(sources[:n], "+"),
		strings.Join(hints[:min(2, len(hints))], ","),
		result.ReadyForGenesis,
	)
}

func min(a, b int) int {
	if a < b {
		return a
	}
	return b
}

// End of file. © 2026 Devin B. Royal. All rights reserved.
