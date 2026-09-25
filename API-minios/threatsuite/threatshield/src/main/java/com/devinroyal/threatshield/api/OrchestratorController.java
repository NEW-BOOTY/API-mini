// threatshield/src/main/java/com/devinroyal/threatshield/api/OrchestratorController.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield.api;

import com.devinroyal.threatshield.common.JsonUtil;
import com.devinroyal.threatshield.common.LogUtil;
import com.devinroyal.threatshield.common.ValidationException;
import com.devinroyal.threatshield.crypto.PostQuantumCryptoService;
import com.devinroyal.threatshield.deepfake.DeepfakeFusionService;
import com.devinroyal.threatshield.meta.MetaLearnerService;
import com.devinroyal.threatshield.model.Inputs;
import com.devinroyal.threatshield.model.Outputs;
import com.devinroyal.threatshield.nlp.ImpersonationDetector;
import com.devinroyal.threatshield.nlp.PhishClassifier;
import com.devinroyal.threatshield.nlp.SentimentToxicityClassifier;
import com.devinroyal.threatshield.nlp.UrlReputationAnalyzer;
import com.devinroyal.threatshield.prov.ProvenanceChecker;
import com.devinroyal.threatshield.service.RiskAggregationService;
import com.devinroyal.threatshield.uba.IsolationAnomalyDetector;
import com.devinroyal.threatshield.uba.SequenceAnomalyDetector;

import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;

/**
 * Orchestrates the full detection pipeline.
 * Accepts JSON input containing text/media/session fields, returns structured JSON risk and actions.
 */
public final class OrchestratorController {

    public static void run(String[] args) {
        String jsonInput;
        if (args != null && args.length > 0) {
            jsonInput = String.join(" ", args).trim();
        } else {
            jsonInput = readStdin();
        }

        Inputs inputs = JsonUtil.parseInputs(jsonInput);
        Outputs.Builder out = Outputs.Builder.create();

        // NLP: phishing, sentiment/toxicity, impersonation, URLs
        var phish = PhishClassifier.score(inputs.text());
        var sentTox = SentimentToxicityClassifier.score(inputs.text());
        var imp = ImpersonationDetector.score(inputs.handle(), inputs.brandAliases());
        var url = UrlReputationAnalyzer.score(inputs.text());

        out.withNlp(phish, sentTox, imp, url);

        // UBA: isolation/sequence anomalies
        var iso = IsolationAnomalyDetector.score(inputs.sessionFeatures());
        var seq = SequenceAnomalyDetector.score(inputs.sessionEvents());
        out.withUba(iso, seq);

        // Deepfake + provenance
        var deepfake = DeepfakeFusionService.score(inputs.mediaMeta());
        var provenance = ProvenanceChecker.score(inputs.mediaMeta());
        out.withMedia(deepfake, provenance);

        // Crypto hooks (no secrets): demonstrate config routing
        var crypto = PostQuantumCryptoService.demo(inputs.cryptoConfig(), inputs.cryptoOp(), inputs.cryptoData());
        out.withCrypto(crypto);

        // Meta learner + policy mapping
        var meta = MetaLearnerService.combine(out.buildScoreMap(), inputs.tier());
        var riskAgg = RiskAggregationService.decide(meta, inputs.policy());
        out.withRisk(meta, riskAgg);

        // Emit JSON
        System.out.println(JsonUtil.toJson(out.build()));
    }

    private static String readStdin() {
        try {
            BufferedReader br = new BufferedReader(new InputStreamReader(System.in, StandardCharsets.UTF_8));
            StringBuilder sb = new StringBuilder();
            String line;
            while ((line = br.readLine()) != null) {
                sb.append(line).append('\n');
            }
            return sb.toString().trim();
        } catch (Exception e) {
            throw new ValidationException("Failed to read stdin: " + e.getMessage(), e);
        }
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
