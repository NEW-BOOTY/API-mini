#!/usr/bin/env bash
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
cd java-project && ./gradlew clean build -x test
podman build -t royal-java-api -f Dockerfile .
podman build -t royal-python-gateway -f ../python-gateway/Dockerfile ../python-gateway
echo "Build complete - ready for podman run"
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
