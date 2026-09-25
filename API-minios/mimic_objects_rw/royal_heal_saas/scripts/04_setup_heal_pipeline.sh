#!/bin/bash
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */
set -euo pipefail
trap 'echo "[ERROR] Script 04 failed at line $LINENO"' ERR

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
BACKEND_DIR="$PROJECT_ROOT/backend"

echo "=== 04: Heal Execution Pipeline ==="
mkdir -p "$BACKEND_DIR/src/main/java/com/royalheal/backend/heal"
mkdir -p "$BACKEND_DIR/src/main/java/com/royalheal/backend/heal/model"
mkdir -p "$BACKEND_DIR/src/main/java/com/royalheal/backend/heal/executor"

# --------------------------------------------------
# HealJob model
# --------------------------------------------------
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/heal/model/HealJob.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.heal.model;

import lombok.AllArgsConstructor;
import lombok.Data;

import java.time.Instant;

@Data
@AllArgsConstructor
public class HealJob {
    public enum Status { REQUESTED, IN_PROGRESS, COMPLETED, FAILED }

    private String jobId;
    private String plan;
    private Status status;
    private String owner; // derived from API key
    private Instant createdAt;
    private Instant updatedAt;
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# --------------------------------------------------
# HealJobManager (in-memory job store)
# --------------------------------------------------
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/heal/HealJobManager.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.heal;

import com.royalheal.backend.heal.model.HealJob;
import org.springframework.stereotype.Component;

import java.time.Instant;
import java.util.*;
import java.util.concurrent.ConcurrentHashMap;

@Component
public class HealJobManager {
    private final Map<String, HealJob> jobs = new ConcurrentHashMap<>();

    public HealJob createJob(String owner, String plan) {
        String id = UUID.randomUUID().toString();
        HealJob job = new HealJob(id, plan, HealJob.Status.REQUESTED,
                owner, Instant.now(), Instant.now());
        jobs.put(id, job);
        return job;
    }

    public Optional<HealJob> getJob(String jobId) {
        return Optional.ofNullable(jobs.get(jobId));
    }

    public HealJob updateStatus(String jobId, HealJob.Status newStatus) {
        HealJob job = jobs.get(jobId);
        if (job == null) throw new NoSuchElementException("Job not found");
        synchronized (job) {
            HealJob updated = new HealJob(job.getJobId(), job.getPlan(), newStatus,
                    job.getOwner(), job.getCreatedAt(), Instant.now());
            jobs.put(jobId, updated);
            return updated;
        }
    }
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# --------------------------------------------------
# HealExecutor (sandboxed execution stub)
# --------------------------------------------------
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/heal/executor/HealExecutor.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.heal.executor;

import com.royalheal.backend.heal.model.HealJob;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

@Component
@Slf4j
public class HealExecutor {

    /**
     * Simulate execution of a healing plan.
     * In production, this would spawn a sandboxed process or container.
     */
    public void execute(HealJob job) {
        log.info("Executing heal job {}", job.getJobId());
        // Simulate work
        try {
            Thread.sleep(2000);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            log.error("Heal interrupted");
        }
        log.info("Heal job {} completed", job.getJobId());
    }
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# --------------------------------------------------
# Update HealController to use pipeline
# --------------------------------------------------
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/controller/HealController.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.controller;

import com.royalheal.backend.auth.ApiKeyStore;
import com.royalheal.backend.heal.HealJobManager;
import com.royalheal.backend.heal.model.HealJob;
import com.royalheal.backend.heal.executor.HealExecutor;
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
        String owner = key.getOwner();
        HealJob job = jobManager.createJob(owner, metadata.toString());
        log.info("Heal job created: {}", job.getJobId());
        // Execute asynchronously (in real life: message queue)
        new Thread(() -> {
            jobManager.updateStatus(job.getJobId(), HealJob.Status.IN_PROGRESS);
            executor.execute(job);
            jobManager.updateStatus(job.getJobId(), HealJob.Status.COMPLETED);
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

cd "$BACKEND_DIR"
echo "Rebuilding with heal pipeline..."
mvn clean package -DskipTests -q
echo "=== Script 04 completed ==="
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */