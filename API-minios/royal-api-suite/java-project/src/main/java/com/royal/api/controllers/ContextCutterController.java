/* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
package com.royal.api.controllers;

import com.royal.api.engines.ContextCutterEngine;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import java.util.Map;

/**
 * Context-Cutter REST API
 * POST /api/context-cutter/optimize → Optimize content for LLM tokens
 */
@RestController
@RequestMapping("/api/context-cutter")
@CrossOrigin(origins = "*", maxAge = 3600)
public class ContextCutterController {

    @Autowired
    private ContextCutterEngine engine;

    @PostMapping("/optimize")
    public ResponseEntity<Map<String, Object>> optimize(
            @RequestHeader("X-API-Key") String apiKey,
            @RequestBody String rawContent) {
        try {
            Map<String, Object> response = engine.optimize(apiKey, rawContent);
            return ResponseEntity.ok(response);
        } catch (SecurityException e) {
            return ResponseEntity.status(401).body(Map.of("error", e.getMessage()));
        } catch (Exception e) {
            return ResponseEntity.status(500).body(Map.of("error", e.getMessage()));
        }
    }
}
