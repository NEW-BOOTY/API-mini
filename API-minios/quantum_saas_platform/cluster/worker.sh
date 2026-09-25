#!/bin/bash
source "${HOME}/.quantum_venv/bin/activate"
cd "${ROOT}/python_backend"
rq worker quantum_jobs --url redis://localhost:6379/0
