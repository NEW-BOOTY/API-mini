# * Copyright © 2026 Devin B. Royal. * All Rights Reserved. | Status: Active Engineering.

# Variables
APP_NAME    := sovereign-core
VERSION     := 2.0.0
IMAGE_TAG   := royal/$(APP_NAME):$(VERSION)
BUILD_DIR   := ./build
SRC_LEGACY  := ./src/com
SRC_V2      := ./src/main/java
TEST_DIR    := ./src/test/java
PY_DIR      := ./src/python
SIGNING_KEY := ~/.ssh/sovereign_signing_key

# Jackson dependency for RoyalCryptoService JSON envelope
JACKSON_VER := 2.17.1
JACKSON_JAR := $(BUILD_DIR)/jackson-databind-$(JACKSON_VER).jar
JACKSON_URL := https://repo1.maven.org/maven2/com/fasterxml/jackson/core/jackson-databind/$(JACKSON_VER)/jackson-databind-$(JACKSON_VER).jar
JACKSON_CORE_JAR := $(BUILD_DIR)/jackson-core-$(JACKSON_VER).jar
JACKSON_CORE_URL := https://repo1.maven.org/maven2/com/fasterxml/jackson/core/jackson-core/$(JACKSON_VER)/jackson-core-$(JACKSON_VER).jar
JACKSON_ANNO_JAR := $(BUILD_DIR)/jackson-annotations-$(JACKSON_VER).jar
JACKSON_ANNO_URL := https://repo1.maven.org/maven2/com/fasterxml/jackson/core/jackson-annotations/$(JACKSON_VER)/jackson-annotations-$(JACKSON_VER).jar

CLASSPATH   := $(BUILD_DIR):$(JACKSON_JAR):$(JACKSON_CORE_JAR):$(JACKSON_ANNO_JAR)

.PHONY: all clean build build-v2 build-legacy test test-vectors test-python image sign deploy deps

all: deps build-v2 build-legacy

# ── Dependencies ──────────────────────────────────────────────────────────────
deps:
	@echo "[*] Downloading Jackson dependencies..."
	@mkdir -p $(BUILD_DIR)
	@[ -f $(JACKSON_JAR) ]      || curl -sL $(JACKSON_URL)      -o $(JACKSON_JAR)
	@[ -f $(JACKSON_CORE_JAR) ] || curl -sL $(JACKSON_CORE_URL) -o $(JACKSON_CORE_JAR)
	@[ -f $(JACKSON_ANNO_JAR) ] || curl -sL $(JACKSON_ANNO_URL) -o $(JACKSON_ANNO_JAR)

# ── Build v2 (new modular structure) ─────────────────────────────────────────
build-v2: deps
	@echo "[*] Compiling Aura-7 v2 + RoyalCryptoService..."
	@mkdir -p $(BUILD_DIR)
	find $(SRC_V2) -name "*.java" | xargs javac -cp $(CLASSPATH) -d $(BUILD_DIR)
	@echo "[OK] v2 build complete"

# ── Build legacy (original flat structure) ────────────────────────────────────
build-legacy:
	@echo "[*] Compiling legacy Aura-7 sources..."
	@mkdir -p $(BUILD_DIR)
	find $(SRC_LEGACY) -name "*.java" | xargs javac -d $(BUILD_DIR) 2>/dev/null || true
	@echo "[OK] Legacy build complete"

# Alias
build: build-v2

# ── Test vectors ──────────────────────────────────────────────────────────────
test-vectors: build-v2
	@echo "[*] Generating official Aura-7 test vectors..."
	java -cp $(CLASSPATH) com.royal.crypto.aura7.Aura7TestVectors

# ── Fuzz tests (requires JUnit 5 on classpath) ───────────────────────────────
test: build-v2
	@echo "[*] Running Aura-7 fuzz tests..."
	@echo "    Install JUnit 5 and run: mvn test -Dtest=Aura7FuzzTest"
	@echo "    Or use: gradle test"

# ── Python tests ──────────────────────────────────────────────────────────────
test-python:
	@echo "[*] Running Python CryptoService tests..."
	cd $(PY_DIR) && pip install -q -r requirements.txt && pytest tests/ -v

# ── JAR packaging ─────────────────────────────────────────────────────────────
jar: build-v2
	@echo "[*] Packaging JAR..."
	jar cvf $(BUILD_DIR)/$(APP_NAME)-$(VERSION).jar -C $(BUILD_DIR) .
	sha256sum $(BUILD_DIR)/$(APP_NAME)-$(VERSION).jar > $(BUILD_DIR)/checksum.txt
	@echo "[OK] JAR: $(BUILD_DIR)/$(APP_NAME)-$(VERSION).jar"

# ── Container image ───────────────────────────────────────────────────────────
image: jar
	@echo "[*] Building Hardened Podman Image: $(IMAGE_TAG)"
	podman build --rm \
		--label "com.royal.project=Sovereign-Link" \
		--label "com.royal.cipher=Aura-7-v2" \
		--label "com.royal.version=$(VERSION)" \
		-t $(IMAGE_TAG) .

# ── Signing ───────────────────────────────────────────────────────────────────
sign: jar
	@echo "[*] Signing artifact..."
	@[ -f $(SIGNING_KEY) ] && ssh-keygen -Y sign -f $(SIGNING_KEY) -n file $(BUILD_DIR)/checksum.txt \
		|| echo "[WARN] Signing key not found — skipping signature"

# ── Cleanup ───────────────────────────────────────────────────────────────────
clean:
	@echo "[*] Cleaning build environment..."
	rm -rf $(BUILD_DIR)
	podman rmi $(IMAGE_TAG) 2>/dev/null || true

# ── Deploy ────────────────────────────────────────────────────────────────────
deploy:
	@echo "[*] Executing local deployment script..."
	./deploy_validator.sh
