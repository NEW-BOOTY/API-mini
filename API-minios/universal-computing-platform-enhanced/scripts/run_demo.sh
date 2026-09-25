#!/usr/bin/env bash
set -e
ucp validate examples/hospital.reality.json
ucp simulate examples/hospital.reality.json --steps 100
