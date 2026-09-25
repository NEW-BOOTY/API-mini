package com.royalheal.backend.billing;
import com.royalheal.backend.repository.UsageEventRepository;
import com.royalheal.backend.model.UsageEventEntity;
import org.springframework.stereotype.Component;
@Component
public class UsageRecorder {
    private final UsageEventRepository usageRepo;
    public UsageRecorder(UsageEventRepository usageRepo) { this.usageRepo = usageRepo; }
    public void recordHealUsage(String apiKeyId, String jobId) {
        UsageEventEntity event = new UsageEventEntity();
        event.setApiKeyId(apiKeyId); event.setJobId(jobId); event.setEventType("HEAL_EXECUTED");
        usageRepo.save(event);
    }
}
