#!/usr/bin/env bash
# Copyright (c) 2026, Devin B. Royal. All rights reserved.
set -euo pipefail
ucp validate examples/hospital.reality.json
ucp simulate examples/hospital.reality.json --steps 100
ucp simulate examples/city.civilization.json --steps 365
ucp trust-score examples/hospital.reality.json
ucp compute-plan examples/api_factory.ucp.json
ucp intelligence-plan examples/api_factory.ucp.json
ucp knowledge-ingest examples/knowledge_genome.json
ucp knowledge-lineage
ucp prove-all
echo "[prove] all commands completed — see reports/final_proof_report.json for the aggregate result"
