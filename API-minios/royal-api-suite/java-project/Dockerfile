# ----------------------------------------------------------
# Dockerfile for royal-java-api
# ----------------------------------------------------------
FROM openjdk:21-jdk-slim
LABEL maintainer="Copyright © 2026 Devin B. Royal"

# Install Postgres client and Redis CLI
RUN apt-get update && \
    apt-get install -y postgresql-client redis-tools curl && \
    rm -rf /var/lib/apt/lists/*

# Set working directory
WORKDIR /app

# Copy application
COPY target/royal-java-api.jar ./royal-java-api.jar

# Copy wait-for dependencies script
COPY wait-for-dependencies.sh /usr/local/bin/wait-for-dependencies.sh
RUN chmod +x /usr/local/bin/wait-for-dependencies.sh

# Entrypoint
ENTRYPOINT ["/usr/local/bin/wait-for-dependencies.sh"]
CMD ["java", "-jar", "royal-java-api.jar"]