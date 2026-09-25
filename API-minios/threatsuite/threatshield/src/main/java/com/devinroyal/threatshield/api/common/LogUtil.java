// threatshield/src/main/java/com/devinroyal/threatshield/common/LogUtil.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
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
        for (int i = 0; i+1 < kv.length; i+=2) {
            m.put(kv[i], kv[i+1]);
        }
        System.err.println(JsonUtil.toJson(m));
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
