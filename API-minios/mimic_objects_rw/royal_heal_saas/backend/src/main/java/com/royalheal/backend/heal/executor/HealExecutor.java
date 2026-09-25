package com.royalheal.backend.heal.executor;
import com.royalheal.backend.heal.model.HealJob;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
@Component
public class HealExecutor {
    private static final Logger log = LoggerFactory.getLogger(HealExecutor.class);
    public void execute(HealJob job) {
        log.info("Executing heal job {}", job.getJobId());
        try { Thread.sleep(2000); } catch (InterruptedException e) { Thread.currentThread().interrupt(); }
        log.info("Heal job {} completed", job.getJobId());
    }
}
