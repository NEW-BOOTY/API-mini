// threatshield/src/test/java/com/devinroyal/threatshield/MetaLearnerServiceTest.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield;

import com.devinroyal.threatshield.meta.MetaLearnerService;
import com.devinroyal.threatshield.service.RiskAggregationService;
import org.junit.jupiter.api.Test;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

public class MetaLearnerServiceTest {
    @Test
    void testRiskCombinationAndDecision() {
        Map<String,Object> meta = MetaLearnerService.combine(Map.of(
                "phish",0.8,"impersonation",0.4,"uba",0.6,"deepfake",0.2,"provenance",0.1
        ), "enterprise");
        Map<String,Object> decision = RiskAggregationService.decide(meta, Map.of());
        assertEquals("action_required", decision.get("action"));
        assertEquals("enterprise", decision.get("tier"));
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
