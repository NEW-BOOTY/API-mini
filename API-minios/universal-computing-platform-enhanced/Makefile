
.PHONY: install doctor test lint prove run-demo clean

install:
	python3 -m venv .venv
	. .venv/bin/activate; pip install -e .[dev]

doctor:
	. .venv/bin/activate; ucp doctor

test:
	. .venv/bin/activate; pytest -q

lint:
	. .venv/bin/activate; python3 -m py_compile $$(find ucp -name '*.py')

prove:
	. .venv/bin/activate; ucp simulate examples/hospital.reality.json --steps 100

run-demo: prove
	@echo "See reports/reality_simulation_report.json"

run-api:
	. .venv/bin/activate; bash scripts/run_api.sh

clean:
	rm -rf .venv reports/*.json receipts/*.json data/keys
