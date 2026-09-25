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
	"math/rand"
	"net/http"
	"net/url"
	"os"
	"strings"
	"time"
)

type Decision struct {
	Attempt          int     `json:"attempt"`
	Status           int     `json:"status"`
	ObservedLatency  int     `json:"observed_latency_ms"`
	ErrorRateEstimate float64 `json:"error_rate_estimate"`
	BackoffMillis     int     `json:"backoff_ms"`
	AllowedRPS        float64 `json:"allowed_rps"`
	Action            string  `json:"action"`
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

func compute(attempt int, status int, latency int, errRate float64, base int, capMs int, jitter float64, rng *rand.Rand) Decision {
	penalty := 1.0 + errRate*2.0
	if status == 429 {
		penalty += 2.5
	} else if status >= 500 {
		penalty += 1.5
	}
	latencyFactor := clamp(float64(latency)/500.0, 0.5, 4.0)
	delay := float64(base) * math.Pow(2, float64(max(0, attempt-1))) * penalty * latencyFactor
	randomness := 1.0 + ((rng.Float64()*2.0 - 1.0) * jitter)
	delay = clamp(delay*randomness, 0, float64(capMs))
	allowed := clamp(100.0/(1.0+penalty+latencyFactor), 0.2, 100.0)
	action := "send"
	if status == 429 || status >= 500 || errRate > 0.25 {
		action = "backoff"
	}
	if delay >= float64(capMs)*0.95 {
		action = "shed_load"
	}
	return Decision{Attempt: attempt, Status: status, ObservedLatency: latency, ErrorRateEstimate: math.Round(errRate*1000) / 1000, BackoffMillis: int(math.Round(delay)), AllowedRPS: math.Round(allowed*100) / 100, Action: action}
}

func max(a, b int) int {
	if a > b {
		return a
	}
	return b
}

func liveProbe(rawurl string, timeout time.Duration) (int, int, error) {
	parsed, err := url.Parse(rawurl)
	if err != nil || parsed.Scheme == "" || parsed.Host == "" {
		return 0, 0, errors.New("invalid --url")
	}
	if parsed.Scheme != "https" {
		fmt.Fprintln(os.Stderr, "warning: live probing non-HTTPS URL; prefer HTTPS")
	}
	client := http.Client{Timeout: timeout}
	start := time.Now()
	resp, err := client.Get(rawurl)
	if err != nil {
		return 599, int(time.Since(start).Milliseconds()), err
	}
	defer resp.Body.Close()
	return resp.StatusCode, int(time.Since(start).Milliseconds()), nil
}

func parseStatuses(raw string) []int {
	parts := strings.Split(raw, ",")
	out := make([]int, 0, len(parts))
	for _, part := range parts {
		var n int
		if _, err := fmt.Sscanf(strings.TrimSpace(part), "%d", &n); err == nil && n >= 100 && n <= 599 {
			out = append(out, n)
		}
	}
	if len(out) == 0 {
		return []int{200, 200, 429, 503, 200}
	}
	return out
}

func main() {
	attempts := flag.Int("attempts", 5, "number of simulated attempts")
	base := flag.Int("base-ms", 125, "base backoff in milliseconds")
	capMs := flag.Int("cap-ms", 8000, "maximum backoff in milliseconds")
	jitter := flag.Float64("jitter", 0.2, "jitter ratio between 0 and 1")
	seed := flag.Int64("seed", 42, "deterministic random seed")
	statusesRaw := flag.String("statuses", "200,200,429,503,200", "comma-separated simulated statuses")
	live := flag.Bool("live", false, "perform explicit live probe instead of local simulation")
	rawurl := flag.String("url", "", "URL for --live mode")
	timeout := flag.Int("timeout-ms", 1500, "live probe timeout")
	flag.Parse()
	if *attempts <= 0 || *base <= 0 || *capMs < *base || *jitter < 0 || *jitter > 1 {
		fmt.Fprintln(os.Stderr, "invalid numeric arguments")
		os.Exit(2)
	}
	rng := rand.New(rand.NewSource(*seed))
	decisions := []Decision{}
	errorEMA := 0.0
	if *live {
		if *rawurl == "" {
			fmt.Fprintln(os.Stderr, "--live requires --url")
			os.Exit(2)
		}
		status, latency, err := liveProbe(*rawurl, time.Duration(*timeout)*time.Millisecond)
		if err != nil {
			fmt.Fprintf(os.Stderr, "live probe warning: %v\n", err)
		}
		errorEMA = 0.7
		if status < 500 && status != 429 {
			errorEMA = 0.05
		}
		decisions = append(decisions, compute(1, status, latency, errorEMA, *base, *capMs, *jitter, rng))
	} else {
		statuses := parseStatuses(*statusesRaw)
		for i := 0; i < *attempts; i++ {
			status := statuses[i%len(statuses)]
			latency := 80 + rng.Intn(900)
			errPoint := 0.0
			if status == 429 || status >= 500 {
				errPoint = 1.0
			}
			errorEMA = 0.65*errorEMA + 0.35*errPoint
			decisions = append(decisions, compute(i+1, status, latency, errorEMA, *base, *capMs, *jitter, rng))
		}
	}
	json.NewEncoder(os.Stdout).Encode(map[string]any{"algorithm": "adaptive_throttle", "decisions": decisions})
}

// End of file. © 2026 Devin B. Royal. All rights reserved.
