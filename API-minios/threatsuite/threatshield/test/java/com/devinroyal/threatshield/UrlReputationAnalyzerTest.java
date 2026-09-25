// threatshield/src/test/java/com/devinroyal/threatshield/UrlReputationAnalyzerTest.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield;

import com.devinroyal.threatshield.nlp.UrlReputationAnalyzer;
import org.junit.jupiter.api.Test;
import java.util.Map;
import static org.junit.jupiter.api.Assertions.*;

public class UrlReputationAnalyzerTest {
    @Test
    void testRiskyUrl() {
        Map<String,Object> r = UrlReputationAnalyzer.score("Check https://paypa1.com/login and https://bit.ly/abc");
        assertEquals("risky_url", r.get("label"));
        assertTrue(((Double) r.get("reputation_score")) >= 0.6);
    }

    @Test
    void testBenignUrl() {
        Map<String,Object> r = UrlReputationAnalyzer.score("Visit https://example.com for info");
        assertEquals("benign_url", r.get("label"));
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
