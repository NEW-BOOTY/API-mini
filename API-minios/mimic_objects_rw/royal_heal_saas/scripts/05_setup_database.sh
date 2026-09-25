#!/bin/bash
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */
set -euo pipefail
trap 'echo "[ERROR] Script 05 failed at line $LINENO"' ERR

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
BACKEND_DIR="$PROJECT_ROOT/backend"
DB_DIR="$PROJECT_ROOT/database"

echo "=== 05: PostgreSQL Schema & Repository Layer ==="
mkdir -p "$DB_DIR/schema"
mkdir -p "$BACKEND_DIR/src/main/java/com/royalheal/backend/model"
mkdir -p "$BACKEND_DIR/src/main/java/com/royalheal/backend/repository"
mkdir -p "$BACKEND_DIR/src/main/resources/db/migration"

# --------------------------------------------------
# SQL schema (foundation)
# --------------------------------------------------
cat > "$DB_DIR/schema/001_create_tables.sql" << 'SQLEOF'
-- /*
--  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
--  */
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

-- /*
--  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
--  */
SQLEOF

# --------------------------------------------------
# Spring Data repositories
# --------------------------------------------------
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/repository/ApiKeyRepository.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.repository;

import com.royalheal.backend.model.ApiKeyEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;

@Repository
public interface ApiKeyRepository extends JpaRepository<ApiKeyEntity, String> {
    Optional<ApiKeyEntity> findByHashedKey(String hashedKey);
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/repository/HealJobRepository.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.repository;

import com.royalheal.backend.model.HealJobEntity;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HealJobRepository extends JpaRepository<HealJobEntity, String> {}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/repository/ExecutionLogRepository.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.repository;

import com.royalheal.backend.model.ExecutionLogEntity;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ExecutionLogRepository extends JpaRepository<ExecutionLogEntity, String> {}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/repository/UsageEventRepository.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.repository;

import com.royalheal.backend.model.UsageEventEntity;
import org.springframework.data.jpa.repository.JpaRepository;

public interface UsageEventRepository extends JpaRepository<UsageEventEntity, String> {}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# --------------------------------------------------
# JPA Entity classes
# --------------------------------------------------
cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/model/ApiKeyEntity.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.model;

import jakarta.persistence.*;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.Instant;

@Entity
@Table(name = "api_keys")
@Data
@NoArgsConstructor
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
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/model/HealJobEntity.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.model;

import jakarta.persistence.*;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.Instant;

@Entity
@Table(name = "heal_jobs")
@Data
@NoArgsConstructor
public class HealJobEntity {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String jobId;
    @Column(nullable = false)
    private String owner;
    @Column(nullable = false)
    private String plan;
    @Column(nullable = false)
    private String status;
    private Instant createdAt = Instant.now();
    private Instant updatedAt = Instant.now();
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/model/ExecutionLogEntity.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.model;

import jakarta.persistence.*;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.Instant;

@Entity
@Table(name = "execution_logs")
@Data
@NoArgsConstructor
public class ExecutionLogEntity {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String id;
    private String jobId;
    @Column(nullable = false)
    private String logLine;
    private Instant timestamp = Instant.now();
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

cat > "$BACKEND_DIR/src/main/java/com/royalheal/backend/model/UsageEventEntity.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend.model;

import jakarta.persistence.*;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.Instant;

@Entity
@Table(name = "usage_events")
@Data
@NoArgsConstructor
public class UsageEventEntity {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String id;
    private String apiKeyId;
    private String jobId;
    @Column(nullable = false)
    private String eventType;
    private Instant createdAt = Instant.now();
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# --------------------------------------------------
# application.properties with JPA auto-update for dev (production would use Flyway)
# --------------------------------------------------
cat > "$BACKEND_DIR/src/main/resources/application.properties" << 'PROPEOF'
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */
server.port=8080
spring.application.name=royal-heal-backend

# Database
spring.datasource.url=jdbc:postgresql://localhost:5432/royal_heal
spring.datasource.username=royal
spring.datasource.password=changeme
spring.jpa.hibernate.ddl-auto=update
spring.jpa.properties.hibernate.dialect=org.hibernate.dialect.PostgreSQLDialect
spring.jpa.show-sql=false

# Actuator
management.endpoints.web.exposure.include=health,info,metrics,prometheus
management.endpoint.health.show-details=always
management.endpoints.web.base-path=/actuator
management.endpoint.health.probes.enabled=true

logging.level.root=INFO
logging.level.com.royalheal=DEBUG
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */
PROPEOF

# Rebuild to pick up JPA dependencies
cd "$BACKEND_DIR"
echo "Rebuilding with database layer..."
mvn clean package -DskipTests -q
echo "=== Script 05 completed ==="
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */