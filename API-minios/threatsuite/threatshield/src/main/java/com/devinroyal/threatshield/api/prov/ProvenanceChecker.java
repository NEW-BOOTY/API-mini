// threatshield/src/main/java/com/devinroyal/threatshield/prov/ProvenanceChecker.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield.prov;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.Map;

public final class ProvenanceChecker {
    private ProvenanceChecker(){}

    public static Map<String,Object> score(Map<String,Object> meta) {
        String src = String.valueOf(meta.getOrDefault("source_url",""));
        boolean wm = Boolean.parseBoolean(String.valueOf(meta.getOrDefault("watermark_valid", true)));
        boolean hashOk = Boolean.parseBoolean(String.valueOf(meta.getOrDefault("hash_ok", true)));

        String chainHash = sha256(src + "|" + wm + "|" + hashOk);
        double authenticity = (wm && hashOk) ? 1.0 : 0.3;

        return Map.of("authenticity", authenticity, "chain_hash", chainHash);
    }

    private static String sha256(String s) {
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            byte[] dig = md.digest(s.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(dig);
        } catch (Exception e) {
            return "";
        }
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
