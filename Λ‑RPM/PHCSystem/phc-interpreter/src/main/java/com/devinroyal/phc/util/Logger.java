package com.devinroyal.phc.util;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
public final class Logger {
    private static final DateTimeFormatter FMT = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss");
    private Logger() {}
    public static void info(String msg) { System.err.println("[INFO]  [" + LocalDateTime.now().format(FMT) + "] " + msg); }
    public static void warn(String msg) { System.err.println("[WARN]  [" + LocalDateTime.now().format(FMT) + "] " + msg); }
    public static void error(String msg) { System.err.println("[ERROR] [" + LocalDateTime.now().format(FMT) + "] " + msg); }
    public static void error(String msg, Throwable t) { error(msg); t.printStackTrace(); }
}
