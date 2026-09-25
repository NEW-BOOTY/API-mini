#!/bin/bash
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */
set -euo pipefail
trap 'echo "[ERROR] Script 06 failed at line $LINENO"' ERR

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
BACKEND_DIR="$PROJECT_ROOT/backend"

echo "=== 06: Stripe Billing Hook ==="
mkdir -p "$BACKEND_DIR/src/main/java/com/royalheal/backend/billing"

# Add Stripe SDK dependency to pom.xml (update)
# We'll append a dependency simply by sed injection after </dependencies>? Safer: provide a new pom with added dep.
# Since we already have a pom, we can insert a new dependency. We'll use an idempotent check and add if not present.
if ! grep -q 'stripe-java' "$BACKEND_DIR/pom.xml"; then
    # Insert Stripe dependency before closing </dependencies>
    sed -i '/<\/dependencies>/i \
        <!-- Stripe --> \
        <dependency> \
            <groupId>com.stripe</groupId> \
            <artifactId>stripe-java</artifactId> \
            <version>24.1.0</version> \
        </dependency>' "$BACKEND_DIR/pom.xml"
fi

# --------------------------------------------------
# StripeWebhookController
# --------------------------------------------------
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/billing/StripeWebhookController.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.billing;

import com.stripe.exception.SignatureVerificationException;
import com.stripe.model.Event;
import com.stripe.net.Webhook;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/stripe/webhook")
@Slf4j
@RequiredArgsConstructor
public class StripeWebhookController {

    @Value("${stripe.webhook.secret}")
    private String webhookSecret;

    private final BillingService billingService;

    @PostMapping
    public ResponseEntity<String> handleWebhook(
            @RequestBody String payload,
            @RequestHeader("Stripe-Signature") String sigHeader) {
        try {
            Event event = Webhook.constructEvent(payload, sigHeader, webhookSecret);
            log.info("Stripe event: id={}, type={}", event.getId(), event.getType());
            billingService.processEvent(event);
            return ResponseEntity.ok("OK");
        } catch (SignatureVerificationException e) {
            log.error("Invalid Stripe signature", e);
            return ResponseEntity.badRequest().body("Invalid signature");
        } catch (Exception e) {
            log.error("Webhook processing error", e);
            return ResponseEntity.status(500).body("Internal error");
        }
    }
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# --------------------------------------------------
# BillingService
# --------------------------------------------------
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/billing/BillingService.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.billing;

import com.stripe.model.Event;
import com.stripe.model.Subscription;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

import java.util.Map;
import java.util.Optional;

@Service
@Slf4j
public class BillingService {

    /**
     * Processes subscription lifecycle events.
     */
    public void processEvent(Event event) {
        Optional<Subscription> subscription = extractSubscription(event);
        subscription.ifPresentOrElse(
                sub -> {
                    String status = sub.getStatus();
                    String customerId = sub.getCustomer();
                    log.info("Subscription {} for customer {} is now {}", sub.getId(), customerId, status);
                    // Update local billing state, enable/disable features based on status
                    updateAccountStatus(customerId, status);
                },
                () -> log.debug("Event {} not related to subscription", event.getType())
        );
    }

    private Optional<Subscription> extractSubscription(Event event) {
        return Optional.ofNullable(event.getDataObjectDeserializer()
                .getObject()
                .filter(obj -> obj instanceof Subscription)
                .map(Subscription.class::cast)
                .orElse(null));
    }

    private void updateAccountStatus(String customerId, String subscriptionStatus) {
        // Placeholder: tie to user/account via API key owner mapping
        log.info("Updating account status for customer {} to {}", customerId, subscriptionStatus);
    }
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# --------------------------------------------------
# Usage event hook (triggered from heal execution)
# We'll extend HealController to send usage event
# --------------------------------------------------
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/billing/UsageRecorder.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.billing;

import com.royalheal.backend.repository.UsageEventRepository;
import com.royalheal.backend.model.UsageEventEntity;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

@Component
@RequiredArgsConstructor
public class UsageRecorder {
    private final UsageEventRepository usageRepo;

    public void recordHealUsage(String apiKeyId, String jobId) {
        UsageEventEntity event = new UsageEventEntity();
        event.setApiKeyId(apiKeyId);
        event.setJobId(jobId);
        event.setEventType("HEAL_EXECUTED");
        usageRepo.save(event);
    }
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# Update HealController to use UsageRecorder after creating job
# We'll just replace the whole file with version including usage recording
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
import com.royalheal.backend.model.ApiKeyEntity;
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

        // Record usage event
        usageRecorder.recordHealUsage(key.getId(), job.getJobId());

        // Async execution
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

# Also need to update ApiKeyStore to work with JPA entity (for production)
# but for this pipeline, it's still in-memory; later migration possible.
# Add stripe keys to application.properties placeholder
cat >> "$BACKEND_DIR/src/main/resources/application.properties" << 'PROPEOF'

# Stripe (fill via environment variables in production)
stripe.webhook.secret=${STRIPE_WEBHOOK_SECRET:}
stripe.api.key=${STRIPE_API_KEY:}
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */
PROPEOF

cd "$BACKEND_DIR"
echo "Rebuilding with Stripe integration..."
mvn clean package -DskipTests -q
echo "=== Script 06 completed ==="
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */