#!/bin/bash
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */
set -euo pipefail
trap 'echo "[ERROR] Script 03 failed at line $LINENO"' ERR

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
BACKEND_DIR="$PROJECT_ROOT/backend"

echo "=== 03: Setting up Auth & API Key System ==="
mkdir -p "$BACKEND_DIR/src/main/java/com/royalheal/backend/auth"
mkdir -p "$BACKEND_DIR/src/main/java/com/royalheal/backend/model"

# --------------------------------------------------
# Model: ApiKey entity (for JPA later, but we keep a simple in-memory store for now)
# --------------------------------------------------
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/model/ApiKey.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.model;

import lombok.AllArgsConstructor;
import lombok.Data;

@Data
@AllArgsConstructor
public class ApiKey {
    private String id;
    private String hashedKey;
    private String owner;
    private boolean active;
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# --------------------------------------------------
# ApiKeyStore (in-memory with hashing)
# --------------------------------------------------
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/auth/ApiKeyStore.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.auth;

import com.royalheal.backend.model.ApiKey;
import org.springframework.stereotype.Component;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Base64;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;

@Component
public class ApiKeyStore {
    private final Map<String, ApiKey> store = new ConcurrentHashMap<>();

    public void addKey(String rawKey, String owner) {
        String hashed = hash(rawKey);
        store.put(hashed, new ApiKey(hashed, hashed, owner, true));
    }

    public Optional<ApiKey> validate(String rawKey) {
        String hashed = hash(rawKey);
        ApiKey key = store.get(hashed);
        if (key != null && key.isActive()) {
            return Optional.of(key);
        }
        return Optional.empty();
    }

    private String hash(String input) {
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            byte[] digest = md.digest(input.getBytes(StandardCharsets.UTF_8));
            return Base64.getEncoder().encodeToString(digest);
        } catch (NoSuchAlgorithmException e) {
            throw new RuntimeException("SHA-256 not available", e);
        }
    }
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# --------------------------------------------------
# ApiKeyAuthFilter (actual filter, replaces stub)
# --------------------------------------------------
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/security/ApiKeyAuthFilter.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.security;

import com.royalheal.backend.auth.ApiKeyStore;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;

@Component
@RequiredArgsConstructor
public class ApiKeyAuthFilter extends OncePerRequestFilter {

    private final ApiKeyStore apiKeyStore;

    @Override
    protected void doFilterInternal(HttpServletRequest request,
                                    HttpServletResponse response,
                                    FilterChain filterChain)
            throws ServletException, IOException {
        String path = request.getRequestURI();
        // Skip public endpoints
        if (path.startsWith("/actuator/health") || path.equals("/api/health")) {
            filterChain.doFilter(request, response);
            return;
        }

        String apiKey = request.getHeader("X-API-Key");
        if (apiKey == null || apiKey.isBlank() || apiKeyStore.validate(apiKey).isEmpty()) {
            response.sendError(HttpStatus.UNAUTHORIZED.value(), "Invalid or missing API key");
            return;
        }
        filterChain.doFilter(request, response);
    }
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# --------------------------------------------------
# Update SecurityConfig to inject the filter
# --------------------------------------------------
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/security/SecurityConfig.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.security;

import lombok.RequiredArgsConstructor;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;

@Configuration
@EnableWebSecurity
@RequiredArgsConstructor
public class SecurityConfig {

    private final ApiKeyAuthFilter apiKeyAuthFilter;

    @Bean
    public SecurityFilterChain filterChain(HttpSecurity http) throws Exception {
        http
            .csrf(csrf -> csrf.disable())
            .sessionManagement(sm -> sm.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            .authorizeHttpRequests(auth -> auth
                .requestMatchers("/actuator/health/**", "/api/health").permitAll()
                .anyRequest().authenticated()
            )
            .addFilterBefore(apiKeyAuthFilter, UsernamePasswordAuthenticationFilter.class)
            .httpBasic(basic -> basic.disable())
            .formLogin(form -> form.disable());
        return http.build();
    }
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# --------------------------------------------------
# Add a test API key seeding endpoint (for dev) – optional, but useful
# --------------------------------------------------
mkdir -p "$BACKEND_DIR/src/main/java/com/royalheal/backend/auth/seed"
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/auth/seed/KeySeeder.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.auth.seed;

import com.royalheal.backend.auth.ApiKeyStore;
import jakarta.annotation.PostConstruct;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

@Component
@Profile("dev")
@RequiredArgsConstructor
@Slf4j
public class KeySeeder {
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

# Build again to include changes
cd "$BACKEND_DIR"
echo "Rebuilding backend with auth..."
mvn clean package -DskipTests -q
echo "=== Script 03 completed ==="
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */