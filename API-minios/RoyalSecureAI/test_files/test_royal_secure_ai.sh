#!/bin/bash

# Copyright © 2025 Devin B. Royal. All Rights Reserved.

# Bash script to test all RoyalSecureAI algorithms and log results
# Usage: ./test_royal_secure_ai.sh <project_dir>
# Example: ./test_royal_secure_ai.sh .

# Exit on error
set -e

# Check for project directory argument
if [ $# -ne 1 ]; then
    echo "Usage: $0 <project_dir>"
    exit 1
fi

PROJECT_DIR="$1"
LOG_DIR="$PROJECT_DIR/logs"
LOG_FILE="$LOG_DIR/test_results.log"
TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')

# Ensure project directory exists
if [ ! -d "$PROJECT_DIR" ]; then
    echo "Error: Directory $PROJECT_DIR does not exist"
    exit 1
fi

# Create log directory and file
mkdir -p "$LOG_DIR"
echo "RoyalSecureAI Test Results - $TIMESTAMP" > "$LOG_FILE"
echo "======================================" >> "$LOG_FILE"

# Function to log messages
log() {
    echo "$1" | tee -a "$LOG_FILE"
}

# Function to check if a file exists
check_file() {
    local file="$1"
    if [ ! -f "$file" ]; then
        log "Error: $file not found. Skipping test."
        return 1
    fi
    return 0
}

# Function to run a test and check for success
run_test() {
    local test_name="$1"
    local command="$2"
    local script_file="$3"
    local requires_torch="$4"
    if check_file "$script_file"; then
        if [ "$requires_torch" = "true" ] && [ "$TORCH_AVAILABLE" = "false" ]; then
            log "Skipping test: $test_name (requires PyTorch, which is not installed)"
        else
            log "Running test: $test_name"
            if eval "$command" >> "$LOG_FILE" 2>&1; then
                log "PASS: $test_name completed successfully"
            else
                log "FAIL: $test_name failed. Check logs for details."
            fi
        fi
    fi
    log "--------------------------------------"
}

# Check Python version
PYTHON_VERSION=$(python3 --version 2>&1 | awk '{print $2}')
PYTHON_MAJOR=$(echo "$PYTHON_VERSION" | cut -d. -f1)
PYTHON_MINOR=$(echo "$PYTHON_VERSION" | cut -d. -f2)
log "Detected Python version: $PYTHON_VERSION"
if [ "$PYTHON_MAJOR" -ne 3 ] || [ "$PYTHON_MINOR" -lt 8 ] || [ "$PYTHON_MINOR" -gt 12 ]; then
    log "Error: Python version $PYTHON_VERSION is incompatible. Please use Python 3.8-3.12."
    exit 1
fi

# Setup virtual environment and install dependencies
log "Setting up environment..."
cd "$PROJECT_DIR"
if [ ! -d "venv" ]; then
    python3 -m venv venv || { log "Error: Failed to create virtual environment"; exit 1; }
fi
source venv/bin/activate || { log "Error: Failed to activate virtual environment"; exit 1; }

# Check if running in conda
TORCH_AVAILABLE="true"
if command -v conda >/dev/null 2>&1; then
    log "Using conda to install dependencies..."
    conda install -y pytorch -c pytorch || {
        log "Warning: Failed to install PyTorch with conda. Skipping torch-dependent tests."
        TORCH_AVAILABLE="false"
    }
    conda install -y numpy scipy pandas tensorflow matplotlib networkx || {
        log "Warning: Some dependencies may have failed to install. Using fallbacks where possible."
    }
    pip install --quiet shap python-snappy || log "Warning: Failed to install shap or python-snappy."
else
    pip install --quiet torch || {
        log "Warning: Failed to install PyTorch with pip. Trying CPU-only wheel..."
        pip install --quiet torch==2.0.1 --index-url https://download.pytorch.org/whl/cpu || {
            log "Warning: Failed to install PyTorch. Skipping torch-dependent tests."
            TORCH_AVAILABLE="false"
        }
    }
    pip install --quiet numpy scipy pandas tensorflow shap matplotlib networkx python-snappy || {
        log "Warning: Some dependencies may have failed to install. Using fallbacks where possible."
    }
fi

# Create __init__.py files to make directories importable
touch "Privacy-Preserving AI Algorithms/__init__.py"
touch "Self-Healing Security Algorithms/__init__.py"
touch "Resilient Installer Verification Algorithms/__init__.py"
touch "Explainable AI for Black-Box Models/__init__.py"
touch "Modular Workflow Optimizers for DevOps/__init__.py"

# Create test directories
mkdir -p test_files install_dir
echo "Vulnerable" > test_files/file1.txt
echo "Safe" > test_files/file2.txt
echo "Source" > source.txt
echo "Test" > install_dir/app1.txt

# Define algorithm file paths
FEDERATED_FILE="Privacy-Preserving AI Algorithms/federated_learning_optimizer.py"
DIFF_PRIVACY_FILE="Privacy-Preserving AI Algorithms/differential_privacy_engine.py"
VULN_PATCHER_FILE="Self-Healing Security Algorithms/vulnerability_patcher.py"
ANOMALY_FILE="Self-Healing Security Algorithms/anomaly_detector.py"
POST_INSTALL_FILE="Resilient Installer Verification Algorithms/post_install_validator.py"
ROLLBACK_FILE="Resilient Installer Verification Algorithms/rollback_installer.py"
EXPLAINER_FILE="Explainable AI for Black-Box Models/model_explainer.py"
VISUAL_EXPLAINER_FILE="Explainable AI for Black-Box Models/neural_visual_explainer.py"
SCRIPT_GENERATOR_FILE="Modular Workflow Optimizers for DevOps/script_generator.py"
DEPENDENCY_SCHEDULER_FILE="Modular Workflow Optimizers for DevOps/dependency_scheduler.py"

# Test 1: Federated Learning Optimizer
log "Preparing test data for federated_learning_optimizer..."
cat << 'EOF' > test_federated.py
import sys
sys.path.append('Privacy-Preserving AI Algorithms')
import torch
import torch.nn as nn
import numpy as np
from federated_learning_optimizer import federated_learning_optimizer, Client
clients = [Client(np.random.rand(100, 10), np.random.randint(0, 2, 100)) for _ in range(3)]
global_model = nn.Sequential(nn.Linear(10, 2), nn.Softmax(dim=1))
result = federated_learning_optimizer(clients, global_model, rounds=2, learning_rate=0.01, framework='pytorch')
print("Final model:", result)
EOF
run_test "Federated Learning Optimizer" "python3 test_federated.py" "$FEDERATED_FILE" "true"

# Test 2: Differential Privacy Engine
log "Preparing test data for differential_privacy_engine..."
cat << 'EOF' > test_diff_privacy.py
import sys
sys.path.append('Privacy-Preserving AI Algorithms')
import torch
from differential_privacy_engine import differential_privacy_engine
data = [(torch.tensor(np.random.rand(32, 10), dtype=torch.float32), torch.tensor(np.random.randint(0, 2, 32), dtype=torch.long)) for _ in range(10)]
model = torch.nn.Sequential(torch.nn.Linear(10, 2), nn.Softmax(dim=1))
result = differential_privacy_engine(model, data, epsilon=1.0, delta=1e-5, clip_norm=1.0, framework='pytorch')
print("Model:", result)
EOF
run_test "Differential Privacy Engine" "python3 test_diff_privacy.py" "$DIFF_PRIVACY_FILE" "true"

# Test 3: Vulnerability Detection and Patching
log "Preparing test data for vulnerability_patcher..."
cat << 'EOF' > test_vuln_patcher.py
import sys
sys.path.append('Self-Healing Security Algorithms')
import os
from vulnerability_patcher import vulnerability_patcher
system_state = {"root_path": "test_files/"}
patch_database = {"file1.txt": "Patched content"}
vulnerability_patcher(system_state, patch_database)
EOF
if [ -f "$VULN_PATCHER_FILE" ]; then
    sed -i.bak 's/while True/for _ in range(1)/' "$VULN_PATCHER_FILE"
fi
run_test "Vulnerability Patcher" "python3 test_vuln_patcher.py" "$VULN_PATCHER_FILE" "false"

# Test 4: Behavioral Anomaly Detector
log "Preparing test data for anomaly_detector..."
cat << 'EOF' > test_anomaly.py
import sys
sys.path.append('Self-Healing Security Algorithms')
import numpy as np
from anomaly_detector import anomaly_detector
events = [{"id": i, "value": np.random.normal(0, 1) if i != 50 else 5.0} for i in range(100)]
model = anomaly_detector(events, window_size=10, threshold=3.0)
print("Model:", model)
EOF
run_test "Behavioral Anomaly Detector" "python3 test_anomaly.py" "$ANOMALY_FILE" "false"

# Test 5: Post-Install Validation
log "Preparing test data for post_install_validator..."
cat << 'EOF' > test_post_install.py
import sys
sys.path.append('Resilient Installer Verification Algorithms')
import os, hashlib
from post_install_validator import post_install_validator
expected_files = [{"name": "app1.txt", "checksum": hashlib.sha256(b"Test").hexdigest()}]
expected_permissions = {"app1.txt": "644"}
services = ["mock_service"]
results = post_install_validator("install_dir", expected_files, expected_permissions, services)
print("Results:", results)
EOF
run_test "Post-Install Validator" "python3 test_post_install.py" "$POST_INSTALL_FILE" "false"

# Test 6: Rollback-Aware Installer
log "Preparing test data for rollback_installer..."
cat << 'EOF' > test_rollback.py
import sys
sys.path.append('Resilient Installer Verification Algorithms')
from rollback_installer import rollback_aware_installer
install_steps = [{"id": 1, "type": "file_copy", "source": "source.txt", "file": "dest.txt"}]
system_state = {"dir": "install_dir/"}
success, log = rollback_aware_installer(install_steps, system_state)
print("Success:", success, "Log:", log)
EOF
run_test "Rollback-Aware Installer" "python3 test_rollback.py" "$ROLLBACK_FILE" "false"

# Test 7: Lightweight Explanation
log "Preparing test data for model_explainer..."
cat << 'EOF' > test_explainer.py
import sys
sys.path.append('Explainable AI for Black-Box Models')
import torch.nn as nn
import numpy as np
from model_explainer import explain_model_prediction
model = nn.Sequential(nn.Linear(10, 2), nn.Softmax(dim=1))
input_data = np.random.rand(1, 10)
feature_names = [f"f{i}" for i in range(10)]
explanation = explain_model_prediction(model, input_data, feature_names)
print("Explanation:", explanation)
EOF
run_test "Lightweight Explanation" "python3 test_explainer.py" "$EXPLAINER_FILE" "true"

# Test 8: Visual Explainer
log "Preparing test data for neural_visual_explainer..."
cat << 'EOF' > test_visual_explainer.py
import sys
sys.path.append('Explainable AI for Black-Box Models')
import torch
from neural_visual_explainer import visual_explainer
model = torch.nn.Sequential(nn.Linear(10, 5), nn.ReLU(), nn.Linear(5, 2))
input_data = torch.tensor(np.random.rand(1, 10), dtype=torch.float32)
result = visual_explainer(model, input_data)
print("Visualization:", result["image"][:50], "...")
EOF
run_test "Visual Explainer" "python3 test_visual_explainer.py" "$VISUAL_EXPLAINER_FILE" "true"

# Test 9: Modular Script Generator
log "Preparing test data for script_generator..."
cat << 'EOF' > test_script_generator.py
import sys
sys.path.append('Modular Workflow Optimizers for DevOps')
from script_generator import generate_modular_scripts
user_intent = '{"tasks": [{"name": "deploy", "actions": "start"}]}'
infra_state = {"resources": ["server1"]}
scripts = generate_modular_scripts(infra_state, user_intent)
print("Scripts:", scripts)
EOF
run_test "Modular Script Generator" "python3 test_script_generator.py" "$SCRIPT_GENERATOR_FILE" "false"

# Test 10: Dependency-Aware Scheduler
log "Preparing test data for dependency_scheduler..."
cat << 'EOF' > test_dependency_scheduler.py
import sys
sys.path.append('Modular Workflow Optimizers for DevOps')
from dependency_scheduler import dependency_aware_scheduler
tasks = [
    {"id": "t1", "run": lambda: print("Task 1")},
    {"id": "t2", "run": lambda: None}
]
dependencies = {"t2": ["t1"]}
scheduled = dependency_aware_scheduler(tasks, dependencies)
print("Scheduled:", [t["id"] for t in scheduled])
EOF
run_test "Dependency-Aware Scheduler" "python3 test_dependency_scheduler.py" "$DEPENDENCY_SCHEDULER_FILE" "false"

# Summary
log "Testing completed. Results in $LOG_FILE"
log "Summary:"
grep -E "PASS|FAIL|Skipping" "$LOG_FILE" | tee -a "$LOG_FILE"

# Cleanup
deactivate || true
log "Cleaned up virtual environment"