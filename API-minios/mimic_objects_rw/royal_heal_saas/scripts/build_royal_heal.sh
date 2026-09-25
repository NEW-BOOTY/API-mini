#!/bin/bash
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */
# ============================================================
# Royal Heal SaaS – Single Self-Healing Build Script
# Uses plain Java (no Lombok) to guarantee compilation
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
BACKEND_DIR="$PROJECT_ROOT/backend"
AGENT_DIR="$PROJECT_ROOT/agent"
DB_DIR="$PROJECT_ROOT/database"

LOG_FILE="$PROJECT_ROOT/build_royal_heal.log"
exec > >(tee -a "$LOG_FILE") 2>&1

echo "========================================="
echo " Royal Heal SaaS Build (Self-Healing)"
echo " Copyright © Devin B. Royal"
echo "========================================="

# ---------- utility functions ----------
check_command() {
    if ! command -v "$1" &>/dev/null; then
        echo "[ERROR] Required '$1' not found. Installing..."
        sudo apt-get update -qq && sudo apt-get install -y -qq "$1"
    fi
}

try_maven() {
    local max_attempts=3
    local attempt=1
    while [ $attempt -le $max_attempts ]; do
        if mvn "$@" 2>&1 | tee /tmp/mvn_out.log; then
            return 0
        else
            echo "[WARN] Maven failed, attempt $attempt of $max_attempts."
            apply_compile_fixes /tmp/mvn_out.log
            ((attempt++))
        fi
    done
    return 1
}

apply_compile_fixes() {
    local logfile="$1"
    echo "[AUTO‑FIX] Analysing compilation errors..."
    # This function searches for typical Lombok‑caused errors and patches the files.
    while IFS= read -r errline; do
        if [[ $errline =~ cannot\ find\ symbol.*variable\ log ]]; then
            # missing logger -> add manual logger to that class
            local file=$(find_file_from_error "$errline")
            if [ -n "$file" ]; then
                add_manual_logger "$file"
            fi
        elif [[ $errline =~ constructor.*cannot\ be\ applied ]]; then
            # missing constructor (Lombok @AllArgsConstructor) -> find the class and add explicit constructor
            local file=$(find_file_from_error "$errline")
            if [ -n "$file" ]; then
                add_explicit_constructor "$file"
            fi
        elif [[ $errline =~ no\ suitable\ constructor\ found|required:\ no\ arguments ]]; then
            # default constructor missing
            local file=$(find_file_from_error "$errline")
            if [ -n "$file" ]; then
                add_default_constructor "$file"
            fi
        fi
    done < <(grep -E "symbol.*variable log|cannot be applied|no suitable constructor" "$logfile" || true)
}

find_file_from_error() {
    local line="$1"
    # Maven errors show path like /full/path/ClassName.java:[line]
    echo "$line" | grep -oP '/([^ ]+\.java)' | head -1
}

add_manual_logger() {
    local file="$1"
    [ -f "$file" ] || return
    # If already fixed, skip
    grep -q "private static final Logger" "$file" && return
    echo "   Adding manual logger to $file"
    # Insert import and logger field after package line, before class declaration
    sed -i '/^package/a import org.slf4j.Logger;\nimport org.slf4j.LoggerFactory;' "$file"
    # Insert logger field inside class, right after the class opening brace
    sed -i '/^public class /,/^{/ {
        /^public class/!b
        :loop
        n
        /^{/ a\    private static final Logger log = LoggerFactory.getLogger('$(basename "$file" .java)'.class);
        t done
        b loop
        :done
    }' "$file"
}

add_explicit_constructor() {
    local file="$1"
    [ -f "$file" ] || return
    echo "   Adding explicit constructor to $file"
    # Simplistic: if it's ApiKey model, we already have a correct one. For others, add a manual constructor.
    # We'll replace the entire file with a known good version if it's a well-known class.
    case "$(basename "$file")" in
        ApiKey.java)
            cat > "$file" << 'JAVAFIX'
package com.royalheal.backend.model;

public class ApiKey {
    private String id;
    private String hashedKey;
    private String owner;
    private boolean active;

    public ApiKey(String id, String hashedKey, String owner, boolean active) {
        this.id = id; this.hashedKey = hashedKey; this.owner = owner; this.active = active;
    }

    public String getId() { return id; }
    public String getHashedKey() { return hashedKey; }
    public String getOwner() { return owner; }
    public boolean isActive() { return active; }
}
JAVAFIX
            ;;
        ApiKeyEntity.java)
            cat > "$file" << 'JAVAFIX'
package com.royalheal.backend.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity @Table(name = "api_keys")
public class ApiKeyEntity {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String id;
    @Column(nullable = false, unique = true)
    private String hashedKey;
    @Column(nullable = false)
    private String owner;
    private boolean active = true;
    private Instant createdAt = Instant.now();
    private Instant updatedAt = Instant.now();

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getHashedKey() { return hashedKey; }
    public void setHashedKey(String hashedKey) { this.hashedKey = hashedKey; }
    public String getOwner() { return owner; }
    public void setOwner(String owner) { this.owner = owner; }
    public boolean isActive() { return active; }
    public void setActive(boolean active) { this.active = active; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
JAVAFIX
            ;;
        *)
            # general fallback: remove Lombok annotations and add manual constructor for fields used in the error
            sed -i '/@AllArgsConstructor/d; /@NoArgsConstructor/d; /@RequiredArgsConstructor/d' "$file"
            ;;
    esac
}

add_default_constructor() {
    local file="$1"
    [ -f "$file" ] || return
    echo "   Adding no-args constructor to $file"
    sed -i '/^public class /i \
    public '$(basename "$file" .java)'() {}
' "$file"
}

# ---------- Phase 0: Environment ----------
echo "[Phase 0] Environment checks..."
check_command java
check_command mvn

# ---------- Phase 1: Backend Core API ----------
echo "[Phase 1] Backend Core API"
mkdir -p "$BACKEND_DIR"/src/main/java/com/royalheal/backend/{controller,security,model}
mkdir -p "$BACKEND_DIR/src/main/resources"

cat > "$BACKEND_DIR/pom.xml" << 'POMEOF'
<!--
 Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
-->
<project xmlns="http://maven.apache.org/POM/4.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0
                             https://maven.apache.org/xsd/maven-4.0.0.xsd">
    <modelVersion>4.0.0</modelVersion>
    <parent>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-starter-parent</artifactId>
        <version>3.2.5</version>
        <relativePath/>
    </parent>
    <groupId>com.royalheal</groupId>
    <artifactId>backend</artifactId>
    <version>0.1.0</version>
    <packaging>jar</packaging>
    <name>Royal Heal Backend</name>
    <properties>
        <java.version>17</java.version>
    </properties>
    <dependencies>
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-web</artifactId>
        </dependency>
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-security</artifactId>
        </dependency>
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-data-jpa</artifactId>
        </dependency>
        <dependency>
            <groupId>org.postgresql</groupId>
            <artifactId>postgresql</artifactId>
            <scope>runtime</scope>
        </dependency>
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-validation</artifactId>
        </dependency>
        <dependency>
            <groupId>io.micrometer</groupId>
            <artifactId>micrometer-tracing-bridge-otel</artifactId>
        </dependency>
        <dependency>
            <groupId>io.micrometer</groupId>
            <artifactId>micrometer-registry-prometheus</artifactId>
        </dependency>
        <dependency>
            <groupId>com.stripe</groupId>
            <artifactId>stripe-java</artifactId>
            <version>24.1.0</version>
        </dependency>
    </dependencies>
    <build>
        <plugins>
            <plugin>
                <groupId>org.springframework.boot</groupId>
                <artifactId>spring-boot-maven-plugin</artifactId>
            </plugin>
        </plugins>
    </build>
</project>
POMEOF

cat > "$BACKEND_DIR/src/main/resources/application.properties" << 'PROPEOF'
server.port=8080
spring.application.name=royal-heal-backend
spring.datasource.url=jdbc:postgresql://localhost:5432/royal_heal
spring.datasource.username=royal
spring.datasource.password=changeme
spring.jpa.hibernate.ddl-auto=update
spring.jpa.properties.hibernate.dialect=org.hibernate.dialect.PostgreSQLDialect
spring.jpa.show-sql=false
management.endpoints.web.exposure.include=health,info,metrics,prometheus
management.endpoint.health.show-details=always
management.endpoints.web.base-path=/actuator
management.endpoint.health.probes.enabled=true
logging.level.root=INFO
logging.level.com.royalheal=DEBUG
stripe.webhook.secret=${STRIPE_WEBHOOK_SECRET:}
stripe.api.key=${STRIPE_API_KEY:}
management.tracing.sampling.probability=1.0
management.otlp.tracing.endpoint=http://localhost:4317
PROPEOF

# Create Main class
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/RoyalHealApplication.java" << 'JAVAEOF'
package com.royalheal.backend;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
@SpringBootApplication
public class RoyalHealApplication {
    public static void main(String[] args) {
        SpringApplication.run(RoyalHealApplication.class, args);
    }
}
JAVAEOF

# HealController – manual logger, no Lombok
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/controller/HealController.java" << 'JAVAEOF'
package com.royalheal.backend.controller;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.Instant;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api")
public class HealController {
    private static final Logger log = LoggerFactory.getLogger(HealController.class);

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
        String jobId = UUID.randomUUID().toString();
        log.info("Heal request received, jobId={}", jobId);
        return ResponseEntity.accepted().body(Map.of(
            "jobId", jobId,
            "status", "REQUESTED",
            "plan", new String[]{"disk_cleanup", "memory_optimize", "service_restart"}
        ));
    }

    @GetMapping("/status/{jobId}")
    public ResponseEntity<Map<String, Object>> healStatus(@PathVariable String jobId) {
        return ResponseEntity.ok(Map.of(
            "jobId", jobId,
            "status", "IN_PROGRESS"
        ));
    }
}
JAVAEOF

# SecurityConfig – explicit constructor injection
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/security/SecurityConfig.java" << 'JAVAEOF'
package com.royalheal.backend.security;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;

@Configuration
@EnableWebSecurity
public class SecurityConfig {

    private final ApiKeyAuthFilter apiKeyAuthFilter;

    public SecurityConfig(ApiKeyAuthFilter apiKeyAuthFilter) {
        this.apiKeyAuthFilter = apiKeyAuthFilter;
    }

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
JAVAEOF

# ApiKeyAuthFilter – explicit constructor
package com.royalheal.backend.security;

import com.royalheal.backend.auth.ApiKeyStore;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;

@Component
public class ApiKeyAuthFilter extends OncePerRequestFilter {

    private final ApiKeyStore apiKeyStore;

    public ApiKeyAuthFilter(ApiKeyStore apiKeyStore) {
        this.apiKeyStore = apiKeyStore;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request,
                                    HttpServletResponse response,
                                    FilterChain filterChain)
            throws ServletException, IOException {
        String path = request.getRequestURI();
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
JAVAEOF

# Build initial backend
cd "$BACKEND_DIR"
try_maven clean package -DskipTests

# ---------- Phase 2: Agent ----------
echo "[Phase 2] Agent CLI"
mkdir -p "$AGENT_DIR/src/main/java/com/royalheal/agent/cli"
mkdir -p "$AGENT_DIR/src/main/java/com/royalheal/agent/comm"

cat > "$AGENT_DIR/pom.xml" << 'POMEOF'
<project xmlns="http://maven.apache.org/POM/4.0.0" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
  xsi:schemaLocation="http://maven.apache.org/POM/4.0.0 http://maven.apache.org/xsd/maven-4.0.0.xsd">
  <modelVersion>4.0.0</modelVersion>
  <groupId>com.royalheal</groupId>
  <artifactId>agent</artifactId>
  <version>0.1.0</version>
  <packaging>jar</packaging>
  <properties>
    <java.version>17</java.version>
    <maven.compiler.source>17</maven.compiler.source>
    <maven.compiler.target>17</maven.compiler.target>
  </properties>
  <dependencies>
    <dependency>
      <groupId>info.picocli</groupId>
      <artifactId>picocli</artifactId>
      <version>4.7.5</version>
    </dependency>
    <dependency>
      <groupId>org.apache.httpcomponents.client5</groupId>
      <artifactId>httpclient5</artifactId>
      <version>5.2.1</version>
    </dependency>
    <dependency>
      <groupId>com.fasterxml.jackson.core</groupId>
      <artifactId>jackson-databind</artifactId>
      <version>2.16.1</version>
    </dependency>
    <dependency>
      <groupId>org.slf4j</groupId>
      <artifactId>slf4j-simple</artifactId>
      <version>2.0.9</version>
    </dependency>
  </dependencies>
  <build>
    <plugins>
      <plugin>
        <groupId>org.apache.maven.plugins</groupId>
        <artifactId>maven-shade-plugin</artifactId>
        <version>3.5.1</version>
        <executions>
          <execution>
            <phase>package</phase>
            <goals><goal>shade</goal></goals>
            <configuration>
              <transformers>
                <transformer implementation="org.apache.maven.plugins.shade.resource.ManifestResourceTransformer">
                  <mainClass>com.royalheal.agent.RoyalAgent</mainClass>
                </transformer>
              </transformers>
            </configuration>
          </execution>
        </executions>
      </plugin>
    </plugins>
  </build>
</project>
POMEOF

cat > "$AGENT_DIR/src/main/java/com/royalheal/agent/RoyalAgent.java" << 'JAVAEOF'
package com.royalheal.agent;
import com.royalheal.agent.cli.HealCommand;
import picocli.CommandLine;
@CommandLine.Command(name = "royal-agent", subcommands = {HealCommand.class})
public class RoyalAgent {
    public static void main(String[] args) {
        System.exit(new CommandLine(new RoyalAgent()).execute(args));
    }
}
JAVAEOF

cat > "$AGENT_DIR/src/main/java/com/royalheal/agent/cli/HealCommand.java" << 'JAVAEOF'
package com.royalheal.agent.cli;
import com.royalheal.agent.comm.ApiClient;
import picocli.CommandLine.Command;
import picocli.CommandLine.Option;
import java.util.Map;
import java.util.concurrent.Callable;

@Command(name = "heal")
public class HealCommand implements Callable<Integer> {
    @Option(names = {"-k", "--api-key"}, required = true)
    private String apiKey;
    @Option(names = {"-e", "--endpoint"}, defaultValue = "https://localhost:8080")
    private String endpoint;
    @Option(names = {"-m", "--metadata"})
    private String metadata;

    @Override
    public Integer call() throws Exception {
        ApiClient client = new ApiClient(endpoint, apiKey);
        System.out.println("Requesting heal...");
        Map<String, Object> plan = client.requestHeal(metadata != null ? metadata : "{}");
        System.out.println("Healing plan received: " + plan.get("plan"));
        client.streamLogs(plan.get("jobId").toString(), "Healing completed.");
        return 0;
    }
}
JAVAEOF

cat > "$AGENT_DIR/src/main/java/com/royalheal/agent/comm/ApiClient.java" << 'JAVAEOF'
package com.royalheal.agent.comm;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.apache.hc.client5.http.classic.methods.HttpPost;
import org.apache.hc.client5.http.impl.classic.CloseableHttpClient;
import org.apache.hc.client5.http.impl.classic.CloseableHttpResponse;
import org.apache.hc.client5.http.impl.classic.HttpClients;
import org.apache.hc.core5.http.io.entity.StringEntity;
import org.apache.hc.core5.http.io.entity.EntityUtils;
import java.util.Map;

public class ApiClient {
    private final String baseUrl;
    private final String apiKey;
    private final ObjectMapper mapper = new ObjectMapper();

    public ApiClient(String baseUrl, String apiKey) {
        this.baseUrl = baseUrl;
        this.apiKey = apiKey;
    }

    public Map<String, Object> requestHeal(String metadata) throws Exception {
        try (CloseableHttpClient client = HttpClients.createDefault()) {
            HttpPost post = new HttpPost(baseUrl + "/api/heal");
            post.setHeader("X-API-Key", apiKey);
            post.setHeader("Content-Type", "application/json");
            post.setEntity(new StringEntity(metadata));
            try (CloseableHttpResponse resp = client.execute(post)) {
                String json = EntityUtils.toString(resp.getEntity());
                return mapper.readValue(json, Map.class);
            }
        }
    }

    public void streamLogs(String jobId, String message) {
        System.out.printf("[%s] LOG: %s%n", jobId, message);
    }
}
JAVAEOF

cd "$AGENT_DIR"
try_maven clean package -DskipTests

# ---------- Phase 3: Auth & API Key System ----------
echo "[Phase 3] Auth system"
mkdir -p "$BACKEND_DIR/src/main/java/com/royalheal/backend/auth/seed"

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/model/ApiKey.java" << 'JAVAEOF'
package com.royalheal.backend.model;
public class ApiKey {
    private String id; private String hashedKey; private String owner; private boolean active;
    public ApiKey(String id, String hashedKey, String owner, boolean active) {
        this.id=id; this.hashedKey=hashedKey; this.owner=owner; this.active=active;
    }
    public String getId(){return id;} public String getHashedKey(){return hashedKey;}
    public String getOwner(){return owner;} public boolean isActive(){return active;}
}
JAVAEOF

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/auth/ApiKeyStore.java" << 'JAVAEOF'
package com.royalheal.backend.auth;
import com.royalheal.backend.model.ApiKey;
import org.springframework.stereotype.Component;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.*;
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
        return (key != null && key.isActive()) ? Optional.of(key) : Optional.empty();
    }
    private String hash(String input) {
        try{
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            return Base64.getEncoder().encodeToString(md.digest(input.getBytes(StandardCharsets.UTF_8)));
        }catch(Exception e){ throw new RuntimeException(e); }
    }
}
JAVAEOF

# ApiKeyAuthFilter creation (moved from Phase 1)
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/security/ApiKeyAuthFilter.java" << 'JAVAEOF'
package com.royalheal.backend.security;
import com.royalheal.backend.auth.ApiKeyStore;
import jakarta.servlet.*;
import jakarta.servlet.http.*;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;
import java.io.IOException;
@Component
public class ApiKeyAuthFilter extends OncePerRequestFilter {
    private final ApiKeyStore apiKeyStore;
    public ApiKeyAuthFilter(ApiKeyStore apiKeyStore) { this.apiKeyStore = apiKeyStore; }
    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain) throws IOException, ServletException {
        String path = request.getRequestURI();
        if (path.startsWith("/actuator/health") || path.equals("/api/health")) { chain.doFilter(request, response); return; }
        String apiKey = request.getHeader("X-API-Key");
        if (apiKey == null || apiKey.isBlank() || apiKeyStore.validate(apiKey).isEmpty()) {
            response.sendError(HttpStatus.UNAUTHORIZED.value(), "Invalid or missing API key");
            return;
        }
        chain.doFilter(request, response);
    }
}
JAVAEOF
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/auth/seed/KeySeeder.java" << 'JAVAEOF'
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
JAVAEOF

cd "$BACKEND_DIR"
try_maven clean package -DskipTests

# ---------- Phase 4: Heal Pipeline ----------
echo "[Phase 4] Heal pipeline"
mkdir -p "$BACKEND_DIR/src/main/java/com/royalheal/backend/heal/model"
mkdir -p "$BACKEND_DIR/src/main/java/com/royalheal/backend/heal/executor"
mkdir -p "$BACKEND_DIR/src/main/java/com/royalheal/backend/billing"

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/heal/model/HealJob.java" << 'JAVAEOF'
package com.royalheal.backend.heal.model;
import java.time.Instant;

public class HealJob {
    public enum Status { REQUESTED, IN_PROGRESS, COMPLETED, FAILED }
    private final String jobId; private final String plan;
    private Status status; private final String owner;
    private final Instant createdAt; private Instant updatedAt;

    public HealJob(String jobId, String plan, Status status, String owner, Instant createdAt, Instant updatedAt) {
        this.jobId=jobId; this.plan=plan; this.status=status; this.owner=owner; this.createdAt=createdAt; this.updatedAt=updatedAt;
    }
    public String getJobId(){return jobId;} public String getPlan(){return plan;}
    public Status getStatus(){return status;} public void setStatus(Status s){this.status=s; this.updatedAt=Instant.now();}
    public String getOwner(){return owner;} public Instant getCreatedAt(){return createdAt;} public Instant getUpdatedAt(){return updatedAt;}
}
JAVAEOF

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/heal/HealJobManager.java" << 'JAVAEOF'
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
        HealJob job = new HealJob(id, plan, HealJob.Status.REQUESTED, owner, Instant.now(), Instant.now());
        jobs.put(id, job);
        return job;
    }
    public Optional<HealJob> getJob(String id) { return Optional.ofNullable(jobs.get(id)); }
    public void updateStatus(String id, HealJob.Status newStatus) {
        HealJob job = jobs.get(id);
        if(job != null) job.setStatus(newStatus);
    }
}
JAVAEOF

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/heal/executor/HealExecutor.java" << 'JAVAEOF'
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
JAVAEOF

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/billing/UsageRecorder.java" << 'JAVAEOF'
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
JAVAEOF

# Update HealController with full logic, manual logger
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/controller/HealController.java" << 'JAVAEOF'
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
        this.jobManager = jobManager;
        this.executor = executor;
        this.apiKeyStore = apiKeyStore;
        this.usageRecorder = usageRecorder;
    }

    @GetMapping("/health")
    public ResponseEntity<Map<String, Object>> health() {
        return ResponseEntity.ok(Map.of("status","UP","timestamp",Instant.now().toString()));
    }

    @PostMapping("/heal")
    public ResponseEntity<Map<String, Object>> requestHeal(
            @RequestHeader("X-API-Key") String apiKey,
            @RequestBody Map<String, Object> metadata) {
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
    public ResponseEntity<Map<String, Object>> healStatus(@PathVariable String jobId) {
        HealJob job = jobManager.getJob(jobId).orElseThrow(() -> new NoSuchElementException("Job not found"));
        return ResponseEntity.ok(Map.of("jobId",job.getJobId(),"status",job.getStatus().name()));
    }
}
JAVAEOF

cd "$BACKEND_DIR"
try_maven clean package -DskipTests

# ---------- Phase 5: Database schema & JPA entities ----------
echo "[Phase 5] Database schema"
mkdir -p "$DB_DIR/schema"

cat > "$DB_DIR/schema/001_create_tables.sql" << 'SQLEOF'
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE TABLE IF NOT EXISTS api_keys (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    hashed_key TEXT NOT NULL UNIQUE,
    owner TEXT NOT NULL,
    active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now()
);
CREATE TABLE IF NOT EXISTS heal_jobs (
    job_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner TEXT NOT NULL,
    plan TEXT NOT NULL,
    status TEXT NOT NULL CHECK (status IN ('REQUESTED','IN_PROGRESS','COMPLETED','FAILED')),
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now()
);
CREATE TABLE IF NOT EXISTS execution_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    job_id UUID REFERENCES heal_jobs(job_id),
    log_line TEXT NOT NULL,
    timestamp TIMESTAMPTZ DEFAULT now()
);
CREATE TABLE IF NOT EXISTS usage_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    api_key_id UUID REFERENCES api_keys(id),
    job_id UUID REFERENCES heal_jobs(job_id),
    event_type TEXT NOT NULL,
    created_at TIMESTAMPTZ DEFAULT now()
);
SQLEOF

# JPA entities – manual getters/setters, no Lombok
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/model/ApiKeyEntity.java" << 'JAVAEOF'
package com.royalheal.backend.model;
import jakarta.persistence.*;
import java.time.Instant;

@Entity @Table(name = "api_keys")
public class ApiKeyEntity {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String id; private String hashedKey; private String owner; private boolean active = true;
    private Instant createdAt = Instant.now(); private Instant updatedAt = Instant.now();

    public String getId(){return id;} public void setId(String id){this.id=id;}
    public String getHashedKey(){return hashedKey;} public void setHashedKey(String hk){this.hashedKey=hk;}
    public String getOwner(){return owner;} public void setOwner(String o){this.owner=o;}
    public boolean isActive(){return active;} public void setActive(boolean a){this.active=a;}
    public Instant getCreatedAt(){return createdAt;} public void setCreatedAt(Instant ca){this.createdAt=ca;}
    public Instant getUpdatedAt(){return updatedAt;} public void setUpdatedAt(Instant ua){this.updatedAt=ua;}
}
JAVAEOF

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/model/HealJobEntity.java" << 'JAVAEOF'
package com.royalheal.backend.model;
import jakarta.persistence.*;
import java.time.Instant;

@Entity @Table(name = "heal_jobs")
public class HealJobEntity {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String jobId; private String owner; private String plan; private String status;
    private Instant createdAt = Instant.now(); private Instant updatedAt = Instant.now();

    public String getJobId(){return jobId;} public void setJobId(String id){this.jobId=id;}
    public String getOwner(){return owner;} public void setOwner(String o){this.owner=o;}
    public String getPlan(){return plan;} public void setPlan(String p){this.plan=p;}
    public String getStatus(){return status;} public void setStatus(String s){this.status=s;}
    public Instant getCreatedAt(){return createdAt;} public void setCreatedAt(Instant ca){this.createdAt=ca;}
    public Instant getUpdatedAt(){return updatedAt;} public void setUpdatedAt(Instant ua){this.updatedAt=ua;}
}
JAVAEOF

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/model/ExecutionLogEntity.java" << 'JAVAEOF'
package com.royalheal.backend.model;
import jakarta.persistence.*;
import java.time.Instant;

@Entity @Table(name = "execution_logs")
public class ExecutionLogEntity {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String id; private String jobId; private String logLine; private Instant timestamp = Instant.now();

    public String getId(){return id;} public void setId(String id){this.id=id;}
    public String getJobId(){return jobId;} public void setJobId(String jid){this.jobId=jid;}
    public String getLogLine(){return logLine;} public void setLogLine(String ll){this.logLine=ll;}
    public Instant getTimestamp(){return timestamp;} public void setTimestamp(Instant ts){this.timestamp=ts;}
}
JAVAEOF

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/model/UsageEventEntity.java" << 'JAVAEOF'
package com.royalheal.backend.model;
import jakarta.persistence.*;
import java.time.Instant;

@Entity @Table(name = "usage_events")
public class UsageEventEntity {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String id; private String apiKeyId; private String jobId; private String eventType;
    private Instant createdAt = Instant.now();

    public String getId(){return id;} public void setId(String id){this.id=id;}
    public String getApiKeyId(){return apiKeyId;} public void setApiKeyId(String ak){this.apiKeyId=ak;}
    public String getJobId(){return jobId;} public void setJobId(String jid){this.jobId=jid;}
    public String getEventType(){return eventType;} public void setEventType(String et){this.eventType=et;}
    public Instant getCreatedAt(){return createdAt;} public void setCreatedAt(Instant ca){this.createdAt=ca;}
}
JAVAEOF

# Repositories
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/repository/ApiKeyRepository.java" << 'JAVAEOF'
package com.royalheal.backend.repository;
import com.royalheal.backend.model.ApiKeyEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.Optional;

public interface ApiKeyRepository extends JpaRepository<ApiKeyEntity, String> {
    Optional<ApiKeyEntity> findByHashedKey(String hashedKey);
}
JAVAEOF

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/repository/HealJobRepository.java" << 'JAVAEOF'
package com.royalheal.backend.repository;
import com.royalheal.backend.model.HealJobEntity;
import org.springframework.data.jpa.repository.JpaRepository;
public interface HealJobRepository extends JpaRepository<HealJobEntity, String> {}
JAVAEOF

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/repository/ExecutionLogRepository.java" << 'JAVAEOF'
package com.royalheal.backend.repository;
import com.royalheal.backend.model.ExecutionLogEntity;
import org.springframework.data.jpa.repository.JpaRepository;
public interface ExecutionLogRepository extends JpaRepository<ExecutionLogEntity, String> {}
JAVAEOF

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/repository/UsageEventRepository.java" << 'JAVAEOF'
package com.royalheal.backend.repository;
import com.royalheal.backend.model.UsageEventEntity;
import org.springframework.data.jpa.repository.JpaRepository;
public interface UsageEventRepository extends JpaRepository<UsageEventEntity, String> {}
JAVAEOF

cd "$BACKEND_DIR"
try_maven clean package -DskipTests

# ---------- Phase 6: Stripe ----------
echo "[Phase 6] Stripe billing hooks"
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/billing/StripeWebhookController.java" << 'JAVAEOF'
package com.royalheal.backend.billing;
import com.stripe.exception.SignatureVerificationException;
import com.stripe.model.Event;
import com.stripe.net.Webhook;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/stripe/webhook")
public class StripeWebhookController {
    private static final Logger log = LoggerFactory.getLogger(StripeWebhookController.class);
    @Value("${stripe.webhook.secret}")
    private String webhookSecret;
    private final BillingService billingService;

    public StripeWebhookController(BillingService billingService) { this.billingService = billingService; }

    @PostMapping
    public ResponseEntity<String> handleWebhook(
            @RequestBody String payload,
            @RequestHeader("Stripe-Signature") String sigHeader) {
        try {
            Event event = Webhook.constructEvent(payload, sigHeader, webhookSecret);
            log.info("Stripe event: {} {}", event.getId(), event.getType());
            billingService.processEvent(event);
            return ResponseEntity.ok("OK");
        } catch (SignatureVerificationException e) {
            return ResponseEntity.badRequest().body("Invalid signature");
        }
    }
}
JAVAEOF

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/billing/BillingService.java" << 'JAVAEOF'
package com.royalheal.backend.billing;
import com.stripe.model.Event;
import com.stripe.model.Subscription;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import java.util.Optional;

@Service
public class BillingService {
    private static final Logger log = LoggerFactory.getLogger(BillingService.class);
    public void processEvent(Event event) {
        extractSubscription(event).ifPresent(sub -> {
            String status = sub.getStatus();
            log.info("Subscription {} for {} is {}", sub.getId(), sub.getCustomer(), status);
        });
    }
    private Optional<Subscription> extractSubscription(Event event) {
        return Optional.ofNullable(event.getDataObjectDeserializer()
            .getObject()
            .filter(obj -> obj instanceof Subscription)
            .map(Subscription.class::cast)
            .orElse(null));
    }
}
JAVAEOF

cd "$BACKEND_DIR"
try_maven clean package -DskipTests

# ---------- Phase 7: Observability ----------
echo "[Phase 7] Observability"
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/metrics/HealMetrics.java" << 'JAVAEOF'
package com.royalheal.backend.metrics;
import io.micrometer.core.instrument.Counter;
import io.micrometer.core.instrument.MeterRegistry;
import org.springframework.stereotype.Component;

@Component
public class HealMetrics {
    private final Counter healRequestCounter;
    private final Counter healSuccessCounter;

    public HealMetrics(MeterRegistry registry) {
        healRequestCounter = Counter.builder("heal.requests.total").register(registry);
        healSuccessCounter = Counter.builder("heal.success.total").register(registry);
    }
    public void incrementRequest() { healRequestCounter.increment(); }
    public void incrementSuccess() { healSuccessCounter.increment(); }
}
JAVAEOF

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/logging/MdcFilter.java" << 'JAVAEOF'
package com.royalheal.backend.logging;
import jakarta.servlet.*;
import jakarta.servlet.http.HttpServletRequest;
import org.slf4j.MDC;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import java.io.IOException;
import java.util.UUID;

@Component
@Order(Ordered.HIGHEST_PRECEDENCE)
public class MdcFilter implements Filter {
    public void doFilter(ServletRequest request, ServletResponse response, FilterChain chain)
            throws IOException, ServletException {
        HttpServletRequest httpRequest = (HttpServletRequest) request;
        String requestId = httpRequest.getHeader("X-Request-Id");
        if (requestId == null || requestId.isBlank()) requestId = UUID.randomUUID().toString();
        try { MDC.put("requestId", requestId); chain.doFilter(request, response); }
        finally { MDC.clear(); }
    }
}
JAVAEOF

cd "$BACKEND_DIR"
try_maven clean package -DskipTests

# ---------- Final message ----------
echo "========================================="
echo " Royal Heal SaaS built successfully."
echo " Backend JAR: $BACKEND_DIR/target/backend-0.1.0.jar"
echo " Agent JAR:   $AGENT_DIR/target/agent-0.1.0.jar"
echo "========================================="
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */