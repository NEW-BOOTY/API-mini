/* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
package com.royal.api.controllers;

import com.royal.api.engines.GhostLinkEngine;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import java.util.Map;

/**
 * Ghost-Link REST API
 * POST /api/ghost-link/trap → Generate honeypot
 * GET  /api/ghost-link/verify/{trapId} → Verify honeypot trigger
 */
@RestController
@RequestMapping("/api/ghost-link")
@CrossOrigin(origins = "*", maxAge = 3600)
public class GhostLinkController {

    @Autowired
    private GhostLinkEngine engine;

    @PostMapping("/trap")
    public ResponseEntity<Map<String, Object>> generateTrap(
            @RequestHeader("X-API-Key") String apiKey) {
        try {
            Map<String, Object> response = engine.generateTrap(apiKey);
            return ResponseEntity.ok(response);
        } catch (SecurityException e) {
            return ResponseEntity.status(401).body(Map.of("error", e.getMessage()));
        }
    }

    @GetMapping("/verify/{trapId}")
    public ResponseEntity<String> verifyTrap(@PathVariable String trapId) {
        String result = engine.verifyTrap(trapId);
        return ResponseEntity.ok(result);
    }
}
