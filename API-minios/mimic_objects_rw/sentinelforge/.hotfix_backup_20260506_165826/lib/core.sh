#!/bin/bash
# SentinelForge Absolute Core Utilities

# Royal Color Palette
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'
BOLD='\033[1m'

log_info() { printf "${GREEN}[$(date +%T)] [INFO]${NC} %s\n" "$1"; }
log_warn() { printf "${YELLOW}[$(date +%T)] [WARN]${NC} %s\n" "$1"; }
log_err()  { printf "${RED}[$(date +%T)] [ERROR]${NC} %s\n" "$1"; }
