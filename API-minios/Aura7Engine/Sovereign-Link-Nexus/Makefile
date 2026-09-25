# * Copyright © 2026 Devin B. Royal. * All Rights Reserved. | Status: Active Engineering.

all: run_sync

compile_java:
	@javac java/com/royal/crypto/Aura7Engine.java

run_sync: compile_java
	@echo "================================================="
	@echo "   OMNI-LANGUAGE SYNCHRONIZATION TEST EXECUTING  "
	@echo "================================================="
	@source config/node_env.sh && java -cp java com.royal.crypto.Aura7Engine
	@source config/node_env.sh && python3 python/telemetry.py
	@source config/node_env.sh && node javascript/validator.js
	@echo "================================================="
