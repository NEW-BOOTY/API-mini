package com.royalheal.backend.controller;
import com.royalheal.backend.auth.ApiKeyStore;
import com.royalheal.backend.billing.UsageRecorder;
import com.royalheal.backend.heal.HealJobManager;
import com.royalheal.backend.heal.model.HealJob;
import com.royalheal.backend.heal.executor.HealExecutor;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import java.time.Instant;
import java.util.Map;
import java.util.NoSuchElementException;
@RestController
@RequestMapping("/api")
public class HealController {
    private static final Logger log = LoggerFactory.getLogger(HealController.class);
    private final HealJobManager jobManager;
    private final HealExecutor executor;
    private final ApiKeyStore apiKeyStore;
    private final UsageRecorder usageRecorder;
    public HealController(HealJobManager jobManager, HealExecutor executor, ApiKeyStore apiKeyStore, UsageRecorder usageRecorder) {
        this.jobManager = jobManager; this.executor = executor; this.apiKeyStore = apiKeyStore; this.usageRecorder = usageRecorder;
    }
    @GetMapping("/health")
    public ResponseEntity<Map<String,Object>> health() {
        return ResponseEntity.ok(Map.of("status","UP","timestamp", Instant.now().toString()));
    }
    @PostMapping("/heal")
    public ResponseEntity<Map<String,Object>> requestHeal(@RequestHeader("X-API-Key") String apiKey,
                                                          @RequestBody Map<String,Object> metadata) {
        var key = apiKeyStore.validate(apiKey).orElseThrow(() -> new SecurityException("Invalid API key"));
        HealJob job = jobManager.createJob(key.getOwner(), metadata.toString());
        log.info("Heal job created: {}", job.getJobId());
        usageRecorder.recordHealUsage(key.getId(), job.getJobId());
        new Thread(() -> {
            jobManager.updateStatus(job.getJobId(), HealJob.Status.IN_PROGRESS);
            executor.execute(job);
            jobManager.updateStatus(job.getJobId(), HealJob.Status.COMPLETED);
        }).start();
        return ResponseEntity.accepted().body(Map.of("jobId",job.getJobId(),"status","REQUESTED","plan",job.getPlan()));
    }
    @GetMapping("/status/{jobId}")
    public ResponseEntity<Map<String,Object>> healStatus(@PathVariable String jobId) {
        HealJob job = jobManager.getJob(jobId).orElseThrow(() -> new NoSuchElementException("Job not found"));
        return ResponseEntity.ok(Map.of("jobId",job.getJobId(),"status",job.getStatus().name()));
    }
}
