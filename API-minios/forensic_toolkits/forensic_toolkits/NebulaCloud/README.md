# NebulaCloud

## Purpose
Multi-Cloud Forensic Harvester for unified evidence gathering.

## Key Features
- Agentless collection\n- Artifact correlation\n- Privacy filters\n- Signed reports

## Tech Stack
- Java (Micronaut)\n- Kafka\n- Elasticsearch\n- Cloud SDKs

## Setup Instructions
1. Ensure Java 17 and Maven are installed.
2. Run `mvn clean install` to build.
3. Run `mvn spring-boot:run` to start the application.
4. For production deployment, build JAR with `mvn package` and run `java -jar target/*.jar`.

## Security Notes
- Use secure key management for any cryptographic operations.
- Configure databases with proper authentication.
- Deploy behind a firewall with TLS enabled.

## Deployment Tips
- Use Docker for containerization.
- Integrate with CI/CD pipelines like GitHub Actions or Jenkins.
