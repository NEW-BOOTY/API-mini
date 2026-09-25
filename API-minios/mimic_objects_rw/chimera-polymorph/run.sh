#!/bin/bash
if [ $# -lt 1 ]; then
    echo "Usage: ./run.sh <scenario.yaml>"
    exit 1
fi
python3 src/py/chimera.py "$1"
