// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

import com.sun.net.httpserver.HttpServer;
import java.io.*;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.regex.*;

public final class RetentionPlannerApi {
    static boolean licensed(com.sun.net.httpserver.HttpExchange ex) {
        String key = ex.getRequestHeaders().getFirst("X-License-Key");
        if (key == null) key = System.getenv("LICENSE_KEY");
        return "DEVIN-ROYAL-ENTERPRISE-2026".equals(key) || "JAVA1KIND-MARKETPLACE-DEMO-KEY".equals(key);
    }
    static List<Integer> nums(String s) {
        Matcher m = Pattern.compile("-?\\d+").matcher(s);
        List<Integer> out = new ArrayList<>();
        while (m.find()) out.add(Integer.parseInt(m.group()));
        return out;
    }
    static String plan(String json) {
        List<Integer> n = nums(json);
        int daily = n.size() > 0 ? n.get(0) : 14;
        int weekly = n.size() > 1 ? n.get(1) : 8;
        int monthly = n.size() > 2 ? n.get(2) : 12;
        int legalHold = n.size() > 3 ? n.get(3) : 0;
        int keep = daily + weekly * 7 + monthly * 30 + legalHold;
        return "{\"algorithm\":\"ChronoVaultRetentionPlanner\",\"keep_days\":" + keep + ",\"tiers\":{\"daily\":" + daily + ",\"weekly\":" + weekly + ",\"monthly\":" + monthly + ",\"legal_hold_days\":" + legalHold + "},\"rotation\":\"grandfather_father_son_plus_legal_hold\"}";
    }
    static void send(com.sun.net.httpserver.HttpExchange ex, int code, String body) throws IOException {
        byte[] data = body.getBytes(StandardCharsets.UTF_8);
        ex.getResponseHeaders().set("Content-Type", "application/json");
        ex.sendResponseHeaders(code, data.length);
        ex.getResponseBody().write(data);
        ex.close();
    }
    public static void main(String[] args) throws Exception {
        if (args.length > 0 && "serve".equals(args[0])) {
            HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 8105), 0);
            server.createContext("/v1/chrono/retention", ex -> {
                if (!licensed(ex)) { send(ex, 401, "{\"error\":\"missing_or_invalid_license_key\"}"); return; }
                String body = new String(ex.getRequestBody().readAllBytes(), StandardCharsets.UTF_8);
                send(ex, 200, plan(body));
            });
            System.out.println("Retention API http://127.0.0.1:8105/v1/chrono/retention");
            server.start();
        } else {
            System.out.println(plan(new String(System.in.readAllBytes(), StandardCharsets.UTF_8)));
        }
    }
}

// End of file. © 2026 Devin B. Royal. All rights reserved.
