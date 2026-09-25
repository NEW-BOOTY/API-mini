#!/bin/bash
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */
set -euo pipefail
trap 'echo "[ERROR] Script 02 failed at line $LINENO"' ERR

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
AGENT_DIR="$PROJECT_ROOT/agent"

echo "=== 02: Building Agent CLI ==="
mkdir -p "$AGENT_DIR/src/main/java/com/royalheal/agent"
mkdir -p "$AGENT_DIR/src/main/resources"

# --------------------------------------------------
# Agent pom.xml (standalone Java CLI)
# --------------------------------------------------
cat > "$AGENT_DIR/pom.xml" << 'POMEOF'
<?xml version="1.0" encoding="UTF-8"?>
<!--
 Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
-->
<project xmlns="http://maven.apache.org/POM/4.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0
                             https://maven.apache.org/xsd/maven-4.0.0.xsd">
    <modelVersion>4.0.0</modelVersion>
    <groupId>com.royalheal</groupId>
    <artifactId>agent</artifactId>
    <version>0.1.0</version>
    <packaging>jar</packaging>
    <name>Royal Heal Agent</name>
    <description>Secure CLI healing agent</description>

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
                <artifactId>maven-jar-plugin</artifactId>
                <version>3.3.0</version>
                <configuration>
                    <archive>
                        <manifest>
                            <mainClass>com.royalheal.agent.RoyalAgent</mainClass>
                        </manifest>
                    </archive>
                </configuration>
            </plugin>
            <plugin>
                <groupId>org.apache.maven.plugins</groupId>
                <artifactId>maven-shade-plugin</artifactId>
                <version>3.5.1</version>
                <executions>
                    <execution>
                        <phase>package</phase>
                        <goals><goal>shade</goal></goals>
                        <configuration>
                            <createDependencyReducedPom>false</createDependencyReducedPom>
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
<!--
 Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
-->
POMEOF

# --------------------------------------------------
# Agent main class
# --------------------------------------------------
cat > "$AGENT_DIR/src/main/java/com/royalheal/agent/RoyalAgent.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.agent;

import com.royalheal.agent.cli.HealCommand;
import picocli.CommandLine;
import picocli.CommandLine.Command;

@Command(
    name = "royal-agent",
    mixinStandardHelpOptions = true,
    version = "Royal Agent 1.0",
    subcommands = {HealCommand.class},
    description = "Secure CLI agent for Royal Heal SaaS."
)
public class RoyalAgent implements Runnable {
    public static void main(String[] args) {
        int exitCode = new CommandLine(new RoyalAgent()).execute(args);
        System.exit(exitCode);
    }

    @Override
    public void run() {
        CommandLine.usage(this, System.out);
    }
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# --------------------------------------------------
# HealCommand (CLI logic)
# --------------------------------------------------
mkdir -p "$AGENT_DIR/src/main/java/com/royalheal/agent/cli"
cat > "$AGENT_DIR/src/main/java/com/royalheal/agent/cli/HealCommand.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.agent.cli;

import com.royalheal.agent.comm.ApiClient;
import picocli.CommandLine.Command;
import picocli.CommandLine.Option;

import java.util.Map;
import java.util.concurrent.Callable;

@Command(name = "heal", description = "Request and execute a healing plan.")
public class HealCommand implements Callable<Integer> {

    @Option(names = {"-k", "--api-key"}, required = true, description = "API key for authentication")
    private String apiKey;

    @Option(names = {"-e", "--endpoint"}, defaultValue = "https://localhost:8080",
            description = "Backend API base URL")
    private String endpoint;

    @Option(names = {"-m", "--metadata"}, description = "Additional JSON metadata")
    private String metadata;

    @Override
    public Integer call() throws Exception {
        ApiClient client = new ApiClient(endpoint, apiKey);
        System.out.println("Requesting heal...");
        Map<String, Object> plan = client.requestHeal(metadata != null ? metadata : "{}");
        System.out.println("Healing plan received: " + plan.get("plan"));
        // Execute healing steps (stub)
        System.out.println("Executing healing steps...");
        client.streamLogs(plan.get("jobId").toString(), "Healing in progress...");
        System.out.println("Healing completed.");
        return 0;
    }
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# --------------------------------------------------
# ApiClient (HTTPS communication)
# --------------------------------------------------
mkdir -p "$AGENT_DIR/src/main/java/com/royalheal/agent/comm"
cat > "$AGENT_DIR/src/main/java/com/royalheal/agent/comm/ApiClient.java" << 'JAVAEOF'
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.agent.comm;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.apache.hc.client5.http.classic.methods.HttpGet;
import org.apache.hc.client5.http.classic.methods.HttpPost;
import org.apache.hc.client5.http.impl.classic.CloseableHttpClient;
import org.apache.hc.client5.http.impl.classic.CloseableHttpResponse;
import org.apache.hc.client5.http.impl.classic.HttpClients;
import org.apache.hc.core5.http.io.entity.EntityUtils;
import org.apache.hc.core5.http.io.entity.StringEntity;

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
        // Stub: in reality would send logs to backend
        System.out.printf("[%s] LOG: %s%n", jobId, message);
    }
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
JAVAEOF

# --------------------------------------------------
# Build agent
# --------------------------------------------------
if ! command -v mvn &> /dev/null; then
    echo "Maven not found. Installing..."
    sudo apt-get update -qq && sudo apt-get install -y -qq maven
fi

cd "$AGENT_DIR"
echo "Building agent..."
mvn clean package -q
echo "Agent JAR built: $(find target -name '*.jar' -not -name 'original*')"
echo "=== Script 02 completed ==="
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */