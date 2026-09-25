// threatshield/src/main/java/com/devinroyal/threatshield/App.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield;

import com.devinroyal.threatshield.api.OrchestratorController;
import com.devinroyal.threatshield.common.LogUtil;
import com.devinroyal.threatshield.common.Version;

/**
 * Main entrypoint. Reads JSON from stdin or args, routes through orchestrator,
 * prints structured JSON to stdout.
 *
 * Security: No secrets, strict input validation, defensive parsing, fail-safe defaults.
 */
public final class App {
    public static void main(String[] args) {
        LogUtil.info("boot", "JAVA1KIND ThreatShield starting", "version", Version.VERSION);
        try {
            OrchestratorController.run(args);
        } catch (Exception e) {
            LogUtil.error("fatal", "Unhandled error: " + e.getMessage(), "exception", e.getClass().getName());
            System.exit(1);
        }
        LogUtil.info("shutdown", "ThreatShield exiting normally");
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
