// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

import com.sun.net.httpserver.HttpServer;
import com.sun.net.httpserver.HttpHandler;
import com.sun.net.httpserver.HttpExchange;
import java.io.*;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.stream.Collectors;
import org.json.JSONObject; // requires json library, simplified here using basic string parsing
// We'll embed a lightweight JSON parser to avoid external dependency.

public class ApiServer {
    private static ThrottlingController controller = new ThrottlingController(100, 10);
    private static final String LICENSE_FILE = System.getenv().getOrDefault("SUITE_ROOT", ".") + "/config/license.key";

    public static void main(String[] args) throws IOException {
        int port = Integer.parseInt(System.getenv().getOrDefault("PORT", "5006"));
        HttpServer server = HttpServer.create(new InetSocketAddress(port), 0);
        server.createContext("/health", new HealthHandler());
        server.createContext("/check", new CheckHandler());
        server.setExecutor(null);
        System.out.println("Throttling API listening on port " + port);
        server.start();
    }

    static class HealthHandler implements HttpHandler {
        public void handle(HttpExchange t) throws IOException {
            sendResponse(t, "{\"status\":\"healthy\"}", 200);
        }
    }

    static class CheckHandler implements HttpHandler {
        public void handle(HttpExchange t) throws IOException {
            if (!checkLicense(t)) {
                sendResponse(t, "{\"error\":\"Invalid license\"}", 403);
                return;
            }
            String body = new BufferedReader(new InputStreamReader(t.getRequestBody()))
                    .lines().collect(Collectors.joining("\n"));
            // Simple JSON parsing: extract tenant and tokens
            String tenantId = extractJsonValue(body, "tenant");
            String tokensStr = extractJsonValue(body, "tokens");
            if (tenantId == null || tokensStr == null) {
                sendResponse(t, "{\"error\":\"Missing tenant/tokens\"}", 400);
                return;
            }
            long tokens = Long.parseLong(tokensStr);
            boolean allowed = controller.allowRequest(tenantId, tokens);
            long remaining = controller.getRemainingTokens(tenantId);
            String resp = String.format("{\"allowed\":%b,\"remaining\":%d}", allowed, remaining);
            sendResponse(t, resp, 200);
        }
    }

    private static boolean checkLicense(HttpExchange t) {
        String key = t.getRequestHeaders().getFirst("License-Key");
        if (key == null) key = System.getenv("LICENSE_KEY");
        if (key == null) return false;
        try {
            String valid = new String(java.nio.file.Files.readAllBytes(java.nio.file.Paths.get(LICENSE_FILE))).trim();
            return valid.equals(key);
        } catch (Exception e) {
            return false;
        }
    }

    private static void sendResponse(HttpExchange t, String response, int code) throws IOException {
        t.sendResponseHeaders(code, response.length());
        OutputStream os = t.getResponseBody();
        os.write(response.getBytes(StandardCharsets.UTF_8));
        os.close();
    }

    private static String extractJsonValue(String json, String key) {
        String search = "\"" + key + "\"";
        int idx = json.indexOf(search);
        if (idx < 0) return null;
        int colon = json.indexOf(':', idx);
        if (colon < 0) return null;
        int start = json.indexOf('"', colon) + 1;
        if (start <= 0) {
            // try number
            int numStart = colon + 1;
            while (numStart < json.length() && Character.isWhitespace(json.charAt(numStart))) numStart++;
            int end = numStart;
            while (end < json.length() && (Character.isDigit(json.charAt(end)) || json.charAt(end)=='-')) end++;
            return json.substring(numStart, end);
        }
        int end = json.indexOf('"', start);
        return json.substring(start, end);
    }
}

// End of file. © 2026 Devin B. Royal. All rights reserved.
