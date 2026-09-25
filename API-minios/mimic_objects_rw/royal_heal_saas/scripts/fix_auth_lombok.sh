#!/bin/bash
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */
# fix_auth_lombok.sh – Replace Lombok-dependent classes with plain Java
set -euo pipefail

BACKEND_DIR="$(cd "$(dirname "$0")/.." && pwd)/backend"
SRC="$BACKEND_DIR/src/main/java/com/royalheal/backend"

echo "Fixing Lombok-dependent auth classes..."

# 1. Replace ApiKey (model) to avoid @AllArgsConstructor
cat > "$SRC/model/ApiKey.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.model;

public class ApiKey {
    private String id;
    private String hashedKey;
    private String owner;
    private boolean active;

    public ApiKey(String id, String hashedKey, String owner, boolean active) {
        this.id = id;
        this.hashedKey = hashedKey;
        this.owner = owner;
        this.active = active;
    }

    public String getId() { return id; }
    public String getHashedKey() { return hashedKey; }
    public String getOwner() { return owner; }
    public boolean isActive() { return active; }
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# 2. Replace KeySeeder to avoid @Slf4j
cat > "$SRC/auth/seed/KeySeeder.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.auth.seed;

import com.royalheal.backend.auth.ApiKeyStore;
import jakarta.annotation.PostConstruct;
import lombok.RequiredArgsConstructor;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

@Component
@Profile("dev")
@RequiredArgsConstructor
public class KeySeeder {
    private static final Logger log = LoggerFactory.getLogger(KeySeeder.class);
    private final ApiKeyStore store;

    @PostConstruct
    public void seed() {
        store.addKey("dev-api-key-change-me", "developer");
        log.warn("Seeded dev API key: dev-api-key-change-me");
    }
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

echo "Auth files fixed. Rebuilding backend..."
cd "$BACKEND_DIR"
mvn clean package -DskipTests -q
echo "Backend rebuilt successfully."
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */