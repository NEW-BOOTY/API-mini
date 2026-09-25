package com.quantumsaas.controller;
import org.springframework.web.bind.annotation.*;
import org.springframework.http.ResponseEntity;
import java.util.Map;
import java.util.HashMap;

@RestController
@RequestMapping("/api/v1")
public class QuantumController {
    @GetMapping("/health")
    public ResponseEntity<Map<String,Object>> health() {
        Map<String,Object> m = new HashMap<>();
        m.put("status", "UP");
        m.put("java_version", System.getProperty("java.version"));
        return ResponseEntity.ok(m);
    }
    @GetMapping("/proxy/quantum")
    public ResponseEntity<String> proxy() {
        // This would forward to Python backend in prod
        return ResponseEntity.ok("Forwarding to quantum engine...");
    }
}
