/* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
package com.royal.api.controllers;

import com.royal.api.engines.NanoCertEngine;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import java.util.Map;

/**
 * Nano-Cert REST API
 * POST /api/nano-cert/seal → Generate ephemeral seal
 * POST /api/nano-cert/verify → Verify seal authenticity
 */
@RestController
@RequestMapping("/api/nano-cert")
@CrossOrigin(origins = "*", maxAge = 3600)
public class NanoCertController {

    @Autowired
    private NanoCertEngine engine;

    @PostMapping("/seal")
    public ResponseEntity<Map<String, Object>> generateSeal(
            @RequestHeader("X-API-Key") String apiKey,
            @RequestBody String data) {
        try {
            Map<String, Object> response = engine.generateSeal(apiKey, data);
            return ResponseEntity.ok(response);
        } catch (SecurityException e) {
            return ResponseEntity.status(401).body(Map.of("error", e.getMessage()));
        } catch (Exception e) {
            return ResponseEntity.status(500).body(Map.of("error", e.getMessage()));
        }
    }

    @PostMapping("/verify")
    public ResponseEntity<Map<String, Object>> verifySeal(
            @RequestParam String sealId,
            @RequestBody String data) {
        try {
            boolean valid = engine.verifySeal(sealId, data);
            return ResponseEntity.ok(Map.of(
                "sealId", sealId,
                "valid", valid,
                "status", valid ? "VERIFIED" : "INVALID"
            ));
        } catch (Exception e) {
            return ResponseEntity.status(500).body(Map.of("error", e.getMessage()));
        }
    }
}
