// threatshield/src/test/java/com/devinroyal/threatshield/PhishClassifierTest.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield;

import com.devinroyal.threatshield.nlp.PhishClassifier;
import org.junit.jupiter.api.Test;
import java.util.Map;
import static org.junit.jupiter.api.Assertions.*;

public class PhishClassifierTest {
    @Test
    void testPhishHighScore() {
        Map<String,Object> r = PhishClassifier.score("Urgent: click here to reset your password");
        assertEquals("phishing", r.get("label"));
        assertTrue(((Double) r.get("phish_score")) >= 0.6);
    }

    @Test
    void testPhishLowScore() {
        Map<String,Object> r = PhishClassifier.score("Hello friend, have a great day!");
        assertEquals("benign", r.get("label"));
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
