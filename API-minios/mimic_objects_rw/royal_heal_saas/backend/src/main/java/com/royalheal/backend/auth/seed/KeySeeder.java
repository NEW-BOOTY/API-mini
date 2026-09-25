package com.royalheal.backend.auth.seed;
import com.royalheal.backend.auth.ApiKeyStore;
import jakarta.annotation.PostConstruct;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;
@Component
@Profile("dev")
public class KeySeeder {
    private static final Logger log = LoggerFactory.getLogger(KeySeeder.class);
    private final ApiKeyStore store;
    public KeySeeder(ApiKeyStore store) { this.store = store; }
    @PostConstruct
    public void seed() {
        store.addKey("dev-api-key-change-me", "developer");
        log.warn("Seeded dev API key: dev-api-key-change-me");
    }
}
