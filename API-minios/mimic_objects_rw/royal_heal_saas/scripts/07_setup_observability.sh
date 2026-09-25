#!/bin/bash
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */
set -euo pipefail
trap 'echo "[ERROR] Script 07 failed at line $LINENO"' ERR

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
BACKEND_DIR="$PROJECT_ROOT/backend"

echo "=== 07: Observability (Structured Logging, Metrics, Tracing) ==="

# Dependencies already included (micrometer, tracing).
# We'll add OpenTelemetry exporter configuration and custom metrics.

# --------------------------------------------------
# Prometheus metrics endpoint already exposed via actuator.
# Add custom metric for heal executions.
# --------------------------------------------------
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/metrics/HealMetrics.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.metrics;

import io.micrometer.core.instrument.Counter;
import io.micrometer.core.instrument.MeterRegistry;
import org.springframework.stereotype.Component;

@Component
public class HealMetrics {
    private final Counter healRequestCounter;
    private final Counter healSuccessCounter;

    public HealMetrics(MeterRegistry registry) {
        healRequestCounter = Counter.builder("heal.requests.total")
                .description("Total number of heal requests")
                .register(registry);
        healSuccessCounter = Counter.builder("heal.success.total")
                .description("Successful heal completions")
                .register(registry);
    }

    public void incrementRequest() {
        healRequestCounter.increment();
    }

    public void incrementSuccess() {
        healSuccessCounter.increment();
    }
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# Update HealController to record metrics
# We'll inject HealMetrics and call methods.
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/controller/HealController.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.controller;

import com.royalheal.backend.auth.ApiKeyStore;
import com.royalheal.backend.billing.UsageRecorder;
import com.royalheal.backend.heal.HealJobManager;
import com.royalheal.backend.heal.model.HealJob;
import com.royalheal.backend.heal.executor.HealExecutor;
import com.royalheal.backend.metrics.HealMetrics;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.Instant;
import java.util.Map;
import java.util.NoSuchElementException;

@RestController
@RequestMapping("/api")
@Slf4j
@RequiredArgsConstructor
public class HealController {

    private final HealJobManager jobManager;
    private final HealExecutor executor;
    private final ApiKeyStore apiKeyStore;
    private final UsageRecorder usageRecorder;
    private final HealMetrics healMetrics;

    @GetMapping("/health")
    public ResponseEntity<Map<String, Object>> health() {
        return ResponseEntity.ok(Map.of(
            "status", "UP",
            "timestamp", Instant.now().toString()
        ));
    }

    @PostMapping("/heal")
    public ResponseEntity<Map<String, Object>> requestHeal(
            @RequestHeader("X-API-Key") String apiKey,
            @RequestBody Map<String, Object> metadata) {
        var key = apiKeyStore.validate(apiKey)
                .orElseThrow(() -> new SecurityException("Invalid API key"));
        healMetrics.incrementRequest();
        String owner = key.getOwner();
        HealJob job = jobManager.createJob(owner, metadata.toString());
        log.info("Heal job created: {}", job.getJobId());

        usageRecorder.recordHealUsage(key.getId(), job.getJobId());

        new Thread(() -> {
            jobManager.updateStatus(job.getJobId(), HealJob.Status.IN_PROGRESS);
            executor.execute(job);
            jobManager.updateStatus(job.getJobId(), HealJob.Status.COMPLETED);
            healMetrics.incrementSuccess();
        }).start();

        return ResponseEntity.accepted().body(Map.of(
            "jobId", job.getJobId(),
            "status", "REQUESTED",
            "plan", job.getPlan()
        ));
    }

    @GetMapping("/status/{jobId}")
    public ResponseEntity<Map<String, Object>> healStatus(@PathVariable String jobId) {
        HealJob job = jobManager.getJob(jobId)
                .orElseThrow(() -> new NoSuchElementException("Job not found"));
        return ResponseEntity.ok(Map.of(
            "jobId", job.getJobId(),
            "status", job.getStatus().name(),
            "details", "owner=" + job.getOwner()
        ));
    }
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# --------------------------------------------------
# Structured logging with MDC via filter
# --------------------------------------------------
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/logging/MdcFilter.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.logging;

import jakarta.servlet.*;
import jakarta.servlet.http.HttpServletRequest;
import org.slf4j.MDC;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.util.UUID;

@Component
@Order(Ordered.HIGHEST_PRECEDENCE)
public class MdcFilter implements Filter {
    @Override
    public void doFilter(ServletRequest request, ServletResponse response, FilterChain chain)
            throws IOException, ServletException {
        HttpServletRequest httpRequest = (HttpServletRequest) request;
        String requestId = httpRequest.getHeader("X-Request-Id");
        if (requestId == null || requestId.isBlank()) {
            requestId = UUID.randomUUID().toString();
        }
        try {
            MDC.put("requestId", requestId);
            chain.doFilter(request, response);
        } finally {
            MDC.clear();
        }
    }
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# --------------------------------------------------
# Tracing configuration (OpenTelemetry exporter to Jaeger/Zipkin)
# We'll provide an auto-configuration hint by adding application properties.
# --------------------------------------------------
cat >> "$BACKEND_DIR/src/main/resources/application.properties" << 'PROPEOF'

# Tracing (OpenTelemetry)
management.tracing.sampling.probability=1.0
management.otlp.tracing.endpoint=http://localhost:4317
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */
PROPEOF

cd "$BACKEND_DIR"
echo "Rebuilding with observability..."
mvn clean package -DskipTests -q
echo "=== Script 07 completed ==="
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */