/* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
package com.royal.api.controllers;

import com.royal.api.engines.GhostLinkEngine;
import com.royal.api.engines.ContextCutterEngine;
import com.royal.api.engines.NanoCertEngine;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import java.util.Map;

@RestController
@RequestMapping("/api")
@CrossOrigin(origins = "*", maxAge = 3600)
public class RoyalApiController {

    @Autowired
    private GhostLinkEngine ghostLinkEngine;

    @Autowired
    private ContextCutterEngine contextCutterEngine;

    @Autowired
    private NanoCertEngine nanoCertEngine;

    @PostMapping("/ghost-link/trap")
    public ResponseEntity<Map<String, Object>> generateTrap(@RequestHeader("X-API-Key") String apiKey) {
        try {
            return ResponseEntity.ok(ghostLinkEngine.generateTrap(apiKey));
        } catch (SecurityException e) {
            return ResponseEntity.status(401).body(Map.of("error", e.getMessage()));
        }
    }

    @GetMapping("/ghost-link/verify/{trapId}")
    public ResponseEntity<String> verifyTrap(@PathVariable String trapId) {
        return ResponseEntity.ok(ghostLinkEngine.verifyTrap(trapId));
    }

    @PostMapping("/context-cutter/optimize")
    public ResponseEntity<Map<String, Object>> optimize(@RequestHeader("X-API-Key") String apiKey, @RequestBody String rawContent) {
        try {
            return ResponseEntity.ok(contextCutterEngine.optimize(apiKey, rawContent));
        } catch (SecurityException e) {
            return ResponseEntity.status(401).body(Map.of("error", e.getMessage()));
        }
    }

    @PostMapping("/nano-cert/seal")
    public ResponseEntity<Map<String, Object>> generateSeal(@RequestHeader("X-API-Key") String apiKey, @RequestBody String data) {
        try {
            return ResponseEntity.ok(nanoCertEngine.generateSeal(apiKey, data));
        } catch (SecurityException e) {
            return ResponseEntity.status(401).body(Map.of("error", e.getMessage()));
        } catch (Exception e) {
            return ResponseEntity.status(500).body(Map.of("error", e.getMessage()));
        }
    }

    @GetMapping("/health")
    public ResponseEntity<Map<String, String>> health() {
        return ResponseEntity.ok(Map.of("status", "healthy"));
    }
}
