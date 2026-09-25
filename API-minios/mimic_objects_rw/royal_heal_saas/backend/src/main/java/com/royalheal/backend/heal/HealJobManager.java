package com.royalheal.backend.heal;
import com.royalheal.backend.heal.model.HealJob;
import org.springframework.stereotype.Component;
import java.time.Instant;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
@Component
public class HealJobManager {
    private final Map<String, HealJob> jobs = new ConcurrentHashMap<>();
    public HealJob createJob(String owner, String plan) {
        String id = UUID.randomUUID().toString();
        HealJob job = new HealJob(id, plan, HealJob.Status.REQUESTED, owner, Instant.now(), Instant.now());
        jobs.put(id, job);
        return job;
    }
    public Optional<HealJob> getJob(String id) { return Optional.ofNullable(jobs.get(id)); }
    public HealJob updateStatus(String id, HealJob.Status newStatus) {
        HealJob job = jobs.get(id);
        if (job != null) job.setStatus(newStatus);
        return job;
    }
}
