#!/bin/bash
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */
# fix_healcontroller_logging.sh – Fix Lombok @Slf4j errors in all build scripts
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGETS=(
    "$SCRIPT_DIR/01_build_backend.sh"
    "$SCRIPT_DIR/04_setup_heal_pipeline.sh"
    "$SCRIPT_DIR/05_setup_database.sh"
    "$SCRIPT_DIR/06_setup_stripe_billing.sh"
    "$SCRIPT_DIR/07_setup_observability.sh"
)

for target in "${TARGETS[@]}"; do
    echo "Patching $target ..."
    python3 << 'PYEOF'
import sys, re

target_file = sys.argv[1] if len(sys.argv) > 1 else exit(1)

with open(target_file, 'r') as f:
    content = f.read()

# The header block we need to patch is inside a heredoc that starts with:
# cat > ".../HealController.java" << 'JAVAEOF'
# and ends with:
# JAVAEOF
# We'll find all such blocks and replace @Slf4j with manual logger.
start_pattern = re.compile(
    r"(cat\s+>\s+\"\$BACKEND_DIR/src/main/java/com/royalheal/backend/controller/HealController\.java\"\s+<<\s+'JAVAEOF'\n)"
    r"(.*?)"
    r"(JAVAEOF\n)",
    re.DOTALL
)

def fix_healcontroller_block(match):
    prefix = match.group(1)
    inner = match.group(2)
    suffix = match.group(3)

    # Remove @Slf4j line
    inner = re.sub(r'@Slf4j\s*\n', '\n', inner)

    # Add Logger import if missing
    if 'import org.slf4j.Logger;' not in inner:
        inner = inner.replace(
            'import lombok.RequiredArgsConstructor;',
            'import lombok.RequiredArgsConstructor;\nimport org.slf4j.Logger;\nimport org.slf4j.LoggerFactory;'
        )

    # Add logger field after the class opening (before any field or constructor)
    # Look for 'public class HealController {' and add logger after it
    class_start = 'public class HealController {'
    logger_field = '\n    private static final Logger log = LoggerFactory.getLogger(HealController.class);\n'
    inner = inner.replace(class_start, class_start + logger_field, 1)

    return prefix + inner + suffix

new_content = start_pattern.sub(fix_healcontroller_block, content)

with open(target_file, 'w') as f:
    f.write(new_content)

print('Patched successfully.')
PYEOF
python3 - "$target" <<< ""
done

echo "All HealController logging fixed."
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */