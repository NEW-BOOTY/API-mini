#!/usr/bin/env bash
# ============================================================================
# Copyright © 2025 Devin B. Royal.
# All Rights Reserved.
# ============================================================================
# JAVA1KIND ThreatShield Bootstrapper
# Purpose: Generate a complete, runnable Maven Java project with all modules,
# tests, build config, and README.
# Mode: Extreme error handling, actionable logging, idempotent directory and file creation.
# ============================================================================

set -Eeuo pipefail
IFS=$'\n\t'
PROJECT_DIR="${PROJECT_DIR:-$(pwd)/threatshield}"
TS="${TS:-JAVA1KIND ThreatShield}"
log() {
local level="$1"; shift
local msg="$"
printf '{"ts":"%s","level":"%s","op":"bootstrap","msg":"%s"}\n' "$(date -u +'%Y-%m-%dT%H:%M:%SZ')" "$level" "$msg" >&2
}
die() { log "ERROR" "$"; exit 1; }
trap 'log "ERROR" "Unhandled error. See prior logs."' ERR
trap 'log "INFO" "Bootstrap script exiting."' EXIT
ensure_dirs() {
log "INFO" "Creating project directory at $PROJECT_DIR"
mkdir -p "$PROJECT_DIR" || die "Cannot create project dir"
mkdir -p "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/api" 
"$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/common" 
"$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/crypto" 
"$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/deepfake" 
"$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/meta" 
"$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/model" 
"$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/nlp" 
"$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/prov" 
"$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/service" 
"$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/uba" 
"$PROJECT_DIR/src/main/resources" 
"$PROJECT_DIR/src/test/java/com/devinroyal/threatshield" || die "Cannot create source tree"
log "INFO" "Directory tree created"
}
write_file() {
local path="$1"; shift
local content="$*"
printf "%s" "$content" > "$path" || die "Failed writing $path"
}
checksum_manifest() {
( cd "$PROJECT_DIR" && find . -type f ! -name "*.zip" -print0 | xargs -0 shasum > checksums.sha1 ) || true
log "INFO" "Checksum manifest generated"
}
zip_project() {
( cd "$PROJECT_DIR/.." && zip -qr "threatshield-1.0.0.zip" "threatshield" ) || die "Zip creation failed"
log "INFO" "Zip archive created: $(dirname "$PROJECT_DIR")/threatshield-1.0.0.zip"
}
generate_pom() {
write_file "$PROJECT_DIR/pom.xml" '

<project xmlns="http://maven.apache.org/POM/4.0.0"
xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
xsi:schemaLocation="http://maven.apache.org/POM/4.0.0 https://maven.apache.org/xsd/maven-4.0.0.xsd">
<modelVersion>4.0.0</modelVersion>
<groupId>com.devinroyal</groupId>
<artifactId>threatshield</artifactId>
<version>1.0.0</version>
<name>JAVA1KIND ThreatShield</name>
<description>Advanced cybersecurity and social media threat detection suite</description>
<properties>
<maven.compiler.source>17</maven.compiler.source>
<maven.compiler.target>17</maven.compiler.target>
<project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>
<junit.version>5.10.2</junit.version>
<jackson.version>2.17.1</jackson.version>
</properties>
<dependencies>
<dependency>
<groupId>com.fasterxml.jackson.core</groupId>
<artifactId>jackson-databind</artifactId>
<version>${jackson.version}</version>
</dependency>
<dependency>
<groupId>com.fasterxml.jackson.core</groupId>
<artifactId>jackson-core</artifactId>
<version>${jackson.version}</version>
</dependency>
<dependency>
<groupId>com.fasterxml.jackson.core</groupId>
<artifactId>jackson-annotations</artifactId>
<version>${jackson.version}</version>
</dependency>
<dependency>
<groupId>org.junit.jupiter</groupId>
<artifactId>junit-jupiter-api</artifactId>
<version>${junit.version}</version>
<scope>test</scope>
</dependency>
<dependency>
<groupId>org.junit.jupiter</groupId>
<artifactId>junit-jupiter-engine</artifactId>
<version>${junit.version}</version>
<scope>test</scope>
</dependency>
</dependencies>
<build>
<plugins>
<plugin>
<groupId>org.apache.maven.plugins</groupId>
<artifactId>maven-jar-plugin</artifactId>
<version>3.4.1</version>
<configuration>
<archive>
<manifest>
<mainClass>com.devinroyal.threatshield.App</mainClass>
</manifest>
</archive>
</configuration>
</plugin>
<plugin>
<groupId>org.apache.maven.plugins</groupId>
<artifactId>maven-surefire-plugin</artifactId>
<version>3.3.0</version>
</plugin>
</plugins>
</build>
</project>
'
}
generate_readme() {
write_file "$PROJECT_DIR/README.md" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/

JAVA1KIND ThreatShield
Enterprise-grade, production-ready Java suite for AI-powered social media threat detection: NLP phishing/impersonation/sentiment/toxicity, UBA anomalies, deepfake fusion, provenance checks, meta-learner stacking, and crypto hooks. Includes CLI orchestrator, structured logging, JSON I/O, and unit tests.
Build
bashmvn -q -e -DskipTests=false clean package
Run
bashecho '\''{
  "text":"Urgent: click here to reset your password https://paypa1.com",
  "handle":"ThreatShieldSupport",
  "aliases":["JAVA1KIND","ThreatShield","YourBrand"],
  "sessionFeatures":{"geo_velocity":300.0,"device_entropy":0.6,"mfa_anomaly":1},
  "sessionEvents":[{"device_id_match":0.7,"ip_reputation":0.8},{"device_id_match":1.0,"ip_reputation":0.1}],
  "mediaMeta":{"compression_level":9,"av_desync_ms":250,"watermark_valid":false,"hash_ok":true,"threshold":0.7},
  "cryptoConfig":{"kem":"lattice-kem-stub","signature":"hash-xmss-stub"},
  "cryptoOp":"sign",
  "cryptoData":"hello",
  "tier":"enterprise",
  "policy":{"override_action":""}
}'\'' | java -jar target/threatshield-1.0.0.jar
Security notes
Strict JSON parsing, safe clamps, and defensive programming.
Crypto stubs are non-production; integrate PQ libs and secure key storage (HSM/vault).
No secrets in logs; JSON stdout, logs on stderr.
Zip
bashcd "$(dirname "$0")"
zip -r threatshield-1.0.0.zip .
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'
}

generate_resources() {
write_file "$PROJECT_DIR/src/main/resources/application.properties" '# /*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
/
app.name=JAVA1KIND ThreatShield
app.version=1.0.0
logging.level=INFO
/
Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'
}

generate_java_sources() {
write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/App.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield;

import com.devinroyal.threatshield.api.OrchestratorController;
import com.devinroyal.threatshield.common.LogUtil;
import com.devinroyal.threatshield.common.Version;
public final class App {
public static void main(String[] args) {
LogUtil.info("boot", "JAVA1KIND ThreatShield starting", "version", Version.VERSION);
try {
OrchestratorController.run(args);
} catch (Exception e) {
LogUtil.error("fatal", "Unhandled error: " + e.getMessage(), "exception", e.getClass().getName());
System.exit(1);
}
LogUtil.info("shutdown", "ThreatShield exiting normally");
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/api/OrchestratorController.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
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
import java.util.Map;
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
var phish = PhishClassifier.score(inputs.text());
var sentTox = SentimentToxicityClassifier.score(inputs.text());
var imp = ImpersonationDetector.score(inputs.handle(), inputs.brandAliases());
var url = UrlReputationAnalyzer.score(inputs.text());
out.withNlp(phish, sentTox, imp, url);
var iso = IsolationAnomalyDetector.score(inputs.sessionFeatures());
var seq = SequenceAnomalyDetector.score(inputs.sessionEvents());
out.withUba(iso, seq);
var deepfake = DeepfakeFusionService.score(inputs.mediaMeta());
var provenance = ProvenanceChecker.score(inputs.mediaMeta());
out.withMedia(deepfake, provenance);
var crypto = PostQuantumCryptoService.demo(inputs.cryptoConfig(), inputs.cryptoOp(), inputs.cryptoData());
out.withCrypto(crypto);
var meta = MetaLearnerService.combine(out.buildScoreMap(), inputs.tier());
var riskAgg = RiskAggregationService.decide(meta, inputs.policy());
out.withRisk(meta, riskAgg);
System.out.println(JsonUtil.toJson(out.build().asMap()));
}
private static String readStdin() {
try {
BufferedReader br = new BufferedReader(new InputStreamReader(System.in, StandardCharsets.UTF_8));
StringBuilder sb = new StringBuilder();
String line;
while ((line = br.readLine()) != null) {
sb.append(line).append("\n");
}
return sb.toString().trim();
} catch (Exception e) {
throw new ValidationException("Failed to read stdin: " + e.getMessage(), e);
}
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/common/LogUtil.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield.common;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;
public final class LogUtil {
private LogUtil() {}
public static void info(String op, String msg, String... kv) {
emit("INFO", op, msg, kv);
}
public static void warn(String op, String msg, String... kv) {
emit("WARN", op, msg, kv);
}
public static void error(String op, String msg, String... kv) {
emit("ERROR", op, msg, kv);
}
private static void emit(String level, String op, String msg, String... kv) {
Map<String, Object> m = new LinkedHashMap<>();
m.put("ts", Instant.now().toString());
m.put("level", level);
m.put("op", op);
m.put("msg", msg);
for (int i = 0; i + 1 < kv.length; i += 2) {
m.put(kv[i], kv[i + 1]);
}
System.err.println(JsonUtil.toJson(m));
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/common/JsonUtil.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield.common;

import com.devinroyal.threatshield.model.Inputs;
import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.util.Map;
public final class JsonUtil {
private static final ObjectMapper MAPPER = new ObjectMapper();
private JsonUtil() {}
public static String toJson(Object obj) {
try {
return MAPPER.writeValueAsString(obj);
} catch (JsonProcessingException e) {
throw new ValidationException("JSON serialization error: " + e.getMessage(), e);
}
}
@SuppressWarnings("unchecked")
public static Inputs parseInputs(String json) {
if (json == null || json.isBlank()) throw new ValidationException("Empty input JSON");
try {
Map<String, Object> m = MAPPER.readValue(json, Map.class);
return Inputs.from(m);
} catch (Exception e) {
throw new ValidationException("Invalid input JSON: " + e.getMessage(), e);
}
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/common/SafeMath.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield.common;

public final class SafeMath {
private SafeMath() {}
public static double clamp01(double v) {
if (Double.isNaN(v) || Double.isInfinite(v)) return 0.0;
return Math.max(0.0, Math.min(1.0, v));
}
public static double safe(double v) {
if (Double.isNaN(v) || Double.isInfinite(v)) return 0.0;
return v;
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/common/ValidationException.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield.common;

public final class ValidationException extends RuntimeException {
public ValidationException(String msg) {
super(msg);
}
public ValidationException(String msg, Throwable cause) {
super(msg, cause);
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/common/Version.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield.common;

public final class Version {
public static final String VERSION = "1.0.0";
private Version() {}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/model/Inputs.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield.model;

import com.devinroyal.threatshield.common.ValidationException;
import java.util.*;
public record Inputs(
String text,
String handle,
List<String> brandAliases,
Map<String, Object> sessionFeatures,
List<Map<String, Object>> sessionEvents,
Map<String, Object> mediaMeta,
Map<String, Object> cryptoConfig,
String cryptoOp,
String cryptoData,
String tier,
Map<String, Object> policy
) {
public static Inputs from(Map<String, Object> m) {
String text = (String) m.getOrDefault("text", "");
String handle = (String) m.getOrDefault("handle", "");
List<String> aliases = castStringList(m.get("aliases"), List.of("java1kind", "threatshield", "yourbrand"));
Map<String, Object> sessFeat = castMap(m.get("sessionFeatures"));
List<Map<String, Object>> sessEvents = castListOfMap(m.get("sessionEvents"));
Map<String, Object> media = castMap(m.get("mediaMeta"));
Map<String, Object> cryptoConf = castMap(m.get("cryptoConfig"));
String cryptoOp = (String) m.getOrDefault("cryptoOp", "kem");
String cryptoData = (String) m.getOrDefault("cryptoData", "");
String tier = (String) m.getOrDefault("tier", "core");
Map<String, Object> policy = castMap(m.get("policy"));
return new Inputs(text, handle, aliases, sessFeat, sessEvents, media, cryptoConf, cryptoOp, cryptoData, tier, policy);
}
private static Map<String, Object> castMap(Object o) {
if (o == null) return new LinkedHashMap<>();
if (o instanceof Map mm) {
Map<String, Object> out = new LinkedHashMap<>();
for (var e : mm.entrySet()) out.put(String.valueOf(e.getKey()), e.getValue());
return out;
}
throw new ValidationException("Expected object map, got: " + o.getClass().getName());
}
private static List<Map<String, Object>> castListOfMap(Object o) {
if (o == null) return new ArrayList<>();
if (o instanceof List<?> lst) {
List<Map<String, Object>> out = new ArrayList<>();
for (Object el : lst) out.add(castMap(el));
return out;
}
throw new ValidationException("Expected list of maps");
}
private static List<String> castStringList(Object o, List<String> def) {
if (o == null) return def;
if (o instanceof List<?> lst) {
List<String> out = new ArrayList<>();
for (Object el : lst) out.add(String.valueOf(el));
return out;
}
throw new ValidationException("Expected list of strings");
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/model/Outputs.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield.model;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;
public final class Outputs {
private final Map<String, Object> m;
private Outputs(Map<String, Object> m) {
this.m = m;
}
public Map<String, Object> asMap() {
return m;
}
public static final class Builder {
private final Map<String, Object> map = new LinkedHashMap<>();
private final Map<String, Double> scores = new LinkedHashMap<>();
private Builder() {
map.put("ts", Instant.now().toString());
}
public static Builder create() {
return new Builder();
}
public Builder withNlp(Map<String, Object> phish, Map<String, Object> sentTox, Map<String, Object> imp, Map<String, Object> url) {
map.put("nlp", Map.of("phish", phish, "sentiment_toxicity", sentTox, "impersonation", imp, "urlrep", url));
scores.put("phish", (Double) phish.getOrDefault("phish_score", 0.0));
scores.put("impersonation", (Double) imp.getOrDefault("impersonation_score", 0.0));
return this;
}
public Builder withUba(Map<String, Object> iso, Map<String, Object> seq) {
map.put("uba", Map.of("isolation", iso, "sequence", seq));
scores.put("uba", ((Double) iso.getOrDefault("score", 0.0) * 0.5) + ((Double) seq.getOrDefault("score", 0.0) * 0.5));
return this;
}
public Builder withMedia(Map<String, Object> deepfake, Map<String, Object> provenance) {
map.put("media", Map.of("deepfake", deepfake, "provenance", provenance));
scores.put("deepfake", (Double) deepfake.getOrDefault("score", 0.0));
scores.put("provenance", 1.0 - (Double) provenance.getOrDefault("authenticity", 1.0));
return this;
}
public Builder withCrypto(Map<String, Object> crypto) {
map.put("crypto", crypto);
return this;
}
public Builder withRisk(Map<String, Object> meta, Map<String, Object> decision) {
map.put("risk", Map.of("meta", meta, "decision", decision));
return this;
}
public Map<String, Double> buildScoreMap() {
return new LinkedHashMap<>(scores);
}
public Outputs build() {
return new Outputs(map);
}
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/nlp/PhishClassifier.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield.nlp;

import com.devinroyal.threatshield.common.SafeMath;
import java.util.List;
import java.util.Locale;
import java.util.Map;
public final class PhishClassifier {
private static final List<String> PHISH_KEYWORDS = List.of("verify your account", "urgent", "password", "login", "reset", "click here");
private static final List<String> SUSPICIOUS_TLDS = List.of(".ru", ".tk", ".cn", ".ml");
private static final List<String> BRAND_TERMS = List.of("java1kind", "threatshield", "yourbrand");
private PhishClassifier() {}
public static Map<String, Object> score(String text) {
String t = (text == null ? "" : text).toLowerCase(Locale.ROOT);
int kwHits = hits(t, PHISH_KEYWORDS);
int brandHits = hits(t, BRAND_TERMS);
int urlHits = hits(t, SUSPICIOUS_TLDS);
double raw = 0.15 * kwHits + 0.25 * urlHits + 0.2 * brandHits;
double score = SafeMath.clamp01(raw);
String label = score >= 0.6 ? "phishing" : "benign";
return Map.of("phish_score", score, "label", label, "kw_hits", kwHits, "url_hits", urlHits, "brand_hits", brandHits);
}
private static int hits(String text, List<String> needles) {
int c = 0;
for (String n : needles) if (text.contains(n)) c++;
return c;
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/nlp/SentimentToxicityClassifier.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield.nlp;

import com.devinroyal.threatshield.common.SafeMath;
import java.util.List;
import java.util.Locale;
import java.util.Map;
public final class SentimentToxicityClassifier {
private static final List<String> NEG = List.of("hate", "awful", "terrible", "scam", "fraud", "bad");
private static final List<String> POS = List.of("love", "great", "awesome", "helpful", "thank", "good");
private static final List<String> TOX = List.of("idiot", "stupid", "dumb", "kill", "trash");
private SentimentToxicityClassifier() {}
public static Map<String, Object> score(String text) {
String t = (text == null ? "" : text).toLowerCase(Locale.ROOT);
int pos = count(t, POS), neg = count(t, NEG), tox = count(t, TOX);
int sentiment = pos - neg;
double sentimentScore = SafeMath.clamp01(0.5 + sentiment * 0.1);
double toxicityScore = SafeMath.clamp01(tox * 0.2);
return Map.of("sentiment", sentimentScore, "toxicity", toxicityScore);
}
private static int count(String text, List<String> words) {
int c = 0;
for (String w : words) if (text.contains(w)) c++;
return c;
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/nlp/ImpersonationDetector.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield.nlp;

import com.devinroyal.threatshield.common.SafeMath;
import java.util.List;
import java.util.Locale;
import java.util.Map;
public final class ImpersonationDetector {
private ImpersonationDetector() {}
public static Map<String, Object> score(String handle, List<String> aliases) {
String h = (handle == null ? "" : handle).toLowerCase(Locale.ROOT);
List<String> al = (aliases == null || aliases.isEmpty()) ? List.of("java1kind", "threatshield", "yourbrand") : aliases;
int minEd = Integer.MAX_VALUE;
for (String a : al) {
int ed = editDistance(h, a.toLowerCase(Locale.ROOT));
minEd = Math.min(minEd, ed);
}
double sim = SafeMath.clamp01(1.0 - (minEd / (double) Math.max(h.length(), 1)));
String label = sim >= 0.7 ? "impersonation_suspected" : "benign";
return Map.of("impersonation_score", sim, "label", label, "handle", h);
}
private static int editDistance(String a, String b) {
int[][] dp = new int[a.length() + 1][b.length() + 1];
for (int i = 0; i <= a.length(); i++) dp[i][0] = i;
for (int j = 0; j <= b.length(); j++) dp[0][j] = j;
for (int i = 1; i <= a.length(); i++)
for (int j = 1; j <= b.length(); j++)
dp[i][j] = Math.min(Math.min(dp[i - 1][j] + 1, dp[i][j - 1] + 1),
dp[i - 1][j - 1] + (a.charAt(i - 1) == b.charAt(j - 1) ? 0 : 1));
return dp[a.length()][b.length()];
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/nlp/UrlReputationAnalyzer.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield.nlp;

import com.devinroyal.threatshield.common.SafeMath;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
public final class UrlReputationAnalyzer {
private static final List<String> BAD_HOSTS = List.of("bit.ly", "tinyurl.com", "drive.google.com", "dropbox.com");
private static final List<String> LOOKALIKES = List.of("paypa1.com", "microsof7.com", "g00gle.com");
private static final Pattern URL = Pattern.compile("https?://[^\s]+", Pattern.CASE_INSENSITIVE);
private UrlReputationAnalyzer() {}
public static Map<String, Object> score(String text) {
String t = (text == null ? "" : text);
List<String> urls = extract(t);
int repHits = hits(urls, BAD_HOSTS);
int lookHits = hits(urls, LOOKALIKES);
double score = SafeMath.clamp01(0.3 * repHits + 0.5 * lookHits + 0.1 * urls.size());
String label = score >= 0.6 ? "risky_url" : "benign_url";
return Map.of("urls", urls, "reputation_score", score, "lookalike_hits", lookHits, "rep_hits", repHits, "label", label);
}
private static List<String> extract(String text) {
List<String> out = new ArrayList<>();
Matcher m = URL.matcher(text);
while (m.find()) out.add(m.group());
return out;
}
private static int hits(List<String> urls, List<String> needles) {
int c = 0;
for (String u : urls)
for (String n : needles)
if (u.toLowerCase(Locale.ROOT).contains(n)) c++;
return c;
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/uba/IsolationAnomalyDetector.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield.uba;

import com.devinroyal.threatshield.common.SafeMath;
import java.util.Map;
public final class IsolationAnomalyDetector {
private IsolationAnomalyDetector() {}
public static Map<String, Object> score(Map<String, Object> features) {
double gv = toDouble(features.get("geo_velocity"));
double de = toDouble(features.get("device_entropy"));
double mfa = toDouble(features.get("mfa_anomaly"));
double raw = 0.002 * gv + 0.3 * de + 0.4 * mfa;
double score = SafeMath.clamp01(raw);
String label = score >= 0.7 ? "anomalous" : "normal";
return Map.of("score", score, "label", label, "features", features);
}
private static double toDouble(Object o) {
if (o == null) return 0.0;
try {
return Double.parseDouble(String.valueOf(o));
} catch (Exception e) {
return 0.0;
}
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/uba/SequenceAnomalyDetector.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield.uba;

import com.devinroyal.threatshield.common.SafeMath;
import java.util.List;
import java.util.Map;
public final class SequenceAnomalyDetector {
private SequenceAnomalyDetector() {}
public static Map<String, Object> score(List<Map<String, Object>> events) {
if (events == null || events.isEmpty()) {
return Map.of("score", 0.0, "label", "normal");
}
double irregular = 0.0;
for (Map<String, Object> e : events) {
double match = toDouble(e.getOrDefault("device_id_match", 1.0));
double ipre = toDouble(e.getOrDefault("ip_reputation", 0.0));
irregular += (1.0 - match) * 0.4;
irregular += ipre * 0.3;
}
double score = SafeMath.clamp01(irregular / events.size());
String label = score >= 0.65 ? "anomalous" : "normal";
return Map.of("score", score, "label", label);
}
private static double toDouble(Object o) {
if (o == null) return 0.0;
try {
return Double.parseDouble(String.valueOf(o));
} catch (Exception e) {
return 0.0;
}
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/deepfake/DeepfakeFusionService.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield.deepfake;

import com.devinroyal.threatshield.common.SafeMath;
import java.util.Map;
public final class DeepfakeFusionService {
private DeepfakeFusionService() {}
public static Map<String, Object> score(Map<String, Object> meta) {
int comp = toInt(meta.getOrDefault("compression_level", 0));
int desync = toInt(meta.getOrDefault("av_desync_ms", 0));
boolean wm = toBool(meta.getOrDefault("watermark_valid", true));
boolean hash = toBool(meta.getOrDefault("hash_ok", true));
double threshold = toDouble(meta.getOrDefault("threshold", 0.7));
double cnn = comp > 7 ? 0.3 : 0.1;
double tx = Math.min(1.0, desync / 1000.0);
double prov = (!wm || !hash) ? 0.5 : 0.0;
double raw = 0.5 * cnn + 0.6 * tx + 0.7 * prov;
double score = SafeMath.clamp01(raw);
String label = score >= threshold ? "deepfake_suspected" : "authentic_likely";
return Map.of("score", score, "label", label, "parts", Map.of("cnn", cnn, "transformer", tx, "provenance", prov));
}
private static int toInt(Object o) {
try {
return Integer.parseInt(String.valueOf(o));
} catch (Exception e) {
return 0;
}
}
private static double toDouble(Object o) {
try {
return Double.parseDouble(String.valueOf(o));
} catch (Exception e) {
return 0.0;
}
}
private static boolean toBool(Object o) {
return Boolean.parseBoolean(String.valueOf(o));
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/prov/ProvenanceChecker.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield.prov;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.HexFormat;
import java.util.Map;
public final class ProvenanceChecker {
private ProvenanceChecker() {}
public static Map<String, Object> score(Map<String, Object> meta) {
String src = String.valueOf(meta.getOrDefault("source_url", ""));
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
} catch (NoSuchAlgorithmException e) {
return "";
}
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/crypto/PostQuantumCryptoService.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield.crypto;

import java.util.Map;
public final class PostQuantumCryptoService {
private PostQuantumCryptoService() {}
public static Map<String, Object> demo(Map<String, Object> conf, String op, String data) {
String kemAlgo = String.valueOf(conf.getOrDefault("kem", "lattice-kem-stub"));
String sigAlgo = String.valueOf(conf.getOrDefault("signature", "hash-xmss-stub"));
if ("kem".equalsIgnoreCase(op)) {
return Map.of("kem_algo", kemAlgo, "public_key", "PUB_STUB", "secret_key", "SEC_STUB");
} else if ("sign".equalsIgnoreCase(op)) {
String sig = sigAlgo + ":" + Integer.toHexString(data.hashCode());
return Map.of("sig_algo", sigAlgo, "signature", sig);
} else {
return Map.of("op", op, "status", "unsupported");
}
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/meta/MetaLearnerService.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield.meta;

import com.devinroyal.threatshield.common.SafeMath;
import java.util.LinkedHashMap;
import java.util.Map;
public final class MetaLearnerService {
private MetaLearnerService() {}
public static Map<String, Object> combine(Map<String, Double> scores, String tier) {
Map<String, Double> w = Map.of("phish", 0.25, "impersonation", 0.2, "uba", 0.25, "deepfake", 0.2, "provenance", 0.1);
double raw = 0.0;
for (var e : w.entrySet()) raw += e.getValue() * scores.getOrDefault(e.getKey(), 0.0);
double calibrated = SafeMath.clamp01(0.1 + 0.9 * raw);
Map<String, Object> out = new LinkedHashMap<>();
out.put("risk", calibrated);
out.put("tier", tier == null ? "core" : tier);
return out;
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/main/java/com/devinroyal/threatshield/service/RiskAggregationService.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield.service;

import java.util.LinkedHashMap;
import java.util.Map;
public final class RiskAggregationService {
private RiskAggregationService() {}
public static Map<String, Object> decide(Map<String, Object> meta, Map<String, Object> policy) {
String tier = String.valueOf(meta.getOrDefault("tier", "core"));
double risk = toDouble(meta.getOrDefault("risk", 0.0));
Map<String, Double> th = Map.of("core", 0.6, "pro", 0.55, "enterprise", 0.5);
double t = th.getOrDefault(tier, 0.6);
String action = risk >= t ? "action_required" : "monitor";
if (policy != null && policy.containsKey("override_action")) {
action = String.valueOf(policy.get("override_action"));
}
Map<String, Object> m = new LinkedHashMap<>();
m.put("action", action);
m.put("threshold", t);
m.put("risk", risk);
m.put("tier", tier);
return m;
}
private static double toDouble(Object o) {
try {
return Double.parseDouble(String.valueOf(o));
} catch (Exception e) {
return 0.0;
}
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'
}

generate_tests() {
write_file "$PROJECT_DIR/src/test/java/com/devinroyal/threatshield/PhishClassifierTest.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield;

import com.devinroyal.threatshield.nlp.PhishClassifier;
import org.junit.jupiter.api.Test;
import java.util.Map;
import static org.junit.jupiter.api.Assertions.*;
public class PhishClassifierTest {
@Test
void testPhishHighScore() {
Map<String, Object> r = PhishClassifier.score("Urgent: click here to reset your password");
assertEquals("phishing", r.get("label"));
assertTrue(((Double) r.get("phish_score")) >= 0.6);
}
@Test
void testPhishLowScore() {
Map<String, Object> r = PhishClassifier.score("Hello friend, have a great day!");
assertEquals("benign", r.get("label"));
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/test/java/com/devinroyal/threatshield/UrlReputationAnalyzerTest.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
package com.devinroyal.threatshield;

import com.devinroyal.threatshield.nlp.UrlReputationAnalyzer;
import org.junit.jupiter.api.Test;
import java.util.Map;
import static org.junit.jupiter.api.Assertions.*;
public class UrlReputationAnalyzerTest {
@Test
void testRiskyUrl() {
Map<String, Object> r = UrlReputationAnalyzer.score("Check https://paypa1.com/login and https://bit.ly/abc");
assertEquals("risky_url", r.get("label"));
assertTrue(((Double) r.get("reputation_score")) >= 0.6);
}
@Test
void testBenignUrl() {
Map<String, Object> r = UrlReputationAnalyzer.score("Visit https://example.com for info");
assertEquals("benign_url", r.get("label"));
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'

write_file "$PROJECT_DIR/src/test/java/com/devinroyal/threatshield/MetaLearnerServiceTest.java" '/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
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
Map<String, Object> meta = MetaLearnerService.combine(Map.of(
"phish", 0.8,
"impersonation", 0.4,
"uba", 0.6,
"deepfake", 0.2,
"provenance", 0.1
), "enterprise");
Map<String, Object> decision = RiskAggregationService.decide(meta, Map.of());
assertEquals("action_required", decision.get("action"));
assertEquals("enterprise", decision.get("tier"));
}
}
/*

Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/'
}

main() {
ensure_dirs
generate_pom
generate_readme
generate_resources
generate_java_sources
generate_tests
checksum_manifest
zip_project
log "INFO" "Project generated at $PROJECT_DIR"
log "INFO" "Build: cd "$PROJECT_DIR" && mvn clean package"
log "INFO" "Run: echo '{...json...}' | java -jar "$PROJECT_DIR/target/threatshield-1.0.0.jar""
}
main "$@"

# ============================================================================
# End of ThreatShield Bootstrapper
# ============================================================================
