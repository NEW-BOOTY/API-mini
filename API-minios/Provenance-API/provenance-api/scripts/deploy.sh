#!/bin/bash
# Deploy API with Docker Compose
# Copyright (c) 2025 Devin B. Royal
docker-compose -f deploy/docker-compose.yml up --build -d
