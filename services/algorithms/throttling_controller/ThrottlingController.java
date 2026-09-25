// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;
import java.util.Map;

public class ThrottlingController {
    private final Map<String, TokenBucket> tenantBuckets = new ConcurrentHashMap<>();
    private final long capacity;
    private final long refillRate; // tokens per second
    private final ScheduledExecutorService scheduler = Executors.newSingleThreadScheduledExecutor();

    public ThrottlingController(long capacity, long refillRate) {
        this.capacity = capacity;
        this.refillRate = refillRate;
        scheduler.scheduleAtFixedRate(this::refillAll, 1, 1, TimeUnit.SECONDS);
    }

    public synchronized boolean allowRequest(String tenantId, long tokens) {
        TokenBucket bucket = tenantBuckets.computeIfAbsent(tenantId, k -> new TokenBucket(capacity));
        if (bucket.currentTokens >= tokens) {
            bucket.currentTokens -= tokens;
            return true;
        }
        return false;
    }

    private void refillAll() {
        for (TokenBucket bucket : tenantBuckets.values()) {
            bucket.currentTokens = Math.min(capacity, bucket.currentTokens + refillRate);
        }
    }

    public long getRemainingTokens(String tenantId) {
        TokenBucket bucket = tenantBuckets.get(tenantId);
        return bucket == null ? capacity : bucket.currentTokens;
    }

    private static class TokenBucket {
        long currentTokens;
        TokenBucket(long capacity) { this.currentTokens = capacity; }
    }
}

// End of file. © 2026 Devin B. Royal. All rights reserved.
