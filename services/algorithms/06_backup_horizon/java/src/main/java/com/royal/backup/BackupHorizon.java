/*
Copyright (c) 2026 Devin B. Royal. All rights reserved.
Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
Proprietary and confidential.
*/

package com.royal.backup;

import java.io.BufferedReader;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

public final class BackupHorizon {
    private record Backup(String path, Instant timestamp, long sizeBytes, String tier, String checksum) {}
    private record Decision(Backup backup, String action, List<String> reasons) {}

    private BackupHorizon() {}

    public static void main(String[] args) {
        try {
            Map<String, String> cli = parseArgs(args);
            if (!cli.containsKey("input")) {
                usage();
                System.exit(2);
            }
            Path input = Path.of(cli.get("input"));
            int daily = parseInt(cli.getOrDefault("daily", "3"), "daily");
            int weekly = parseInt(cli.getOrDefault("weekly", "4"), "weekly");
            int monthly = parseInt(cli.getOrDefault("monthly", "6"), "monthly");
            int yearly = parseInt(cli.getOrDefault("yearly", "2"), "yearly");
            long budgetBytes = parseSize(cli.getOrDefault("budget", "0"));
            List<Backup> backups = readBackups(input);
            List<Decision> decisions = optimize(backups, daily, weekly, monthly, yearly, budgetBytes);
            emitJson(decisions);
        } catch (Exception ex) {
            System.err.println("BackupHorizon error: " + ex.getMessage());
            System.exit(1);
        }
    }

    private static void usage() {
        System.err.println("BackupHorizon — smart backup rotation and retention optimizer");
        System.err.println("Usage: java com.royal.backup.BackupHorizon --input FILE [--daily 3] [--weekly 4] [--monthly 6] [--yearly 2] [--budget 10GB]");
    }

    private static Map<String, String> parseArgs(String[] args) {
        Map<String, String> out = new HashMap<>();
        for (int i = 0; i < args.length; i++) {
            String arg = args[i];
            if (arg.equals("--help") || arg.equals("-h")) {
                usage();
                System.exit(0);
            }
            if (!arg.startsWith("--")) {
                throw new IllegalArgumentException("unknown argument: " + arg);
            }
            String key = arg.substring(2);
            if (i + 1 >= args.length) {
                throw new IllegalArgumentException("missing value for " + arg);
            }
            out.put(key, args[++i]);
        }
        return out;
    }

    private static int parseInt(String value, String name) {
        int parsed = Integer.parseInt(value);
        if (parsed < 0) throw new IllegalArgumentException(name + " must be non-negative");
        return parsed;
    }

    private static long parseSize(String value) {
        String normalized = value.trim().toUpperCase(Locale.ROOT);
        if (normalized.equals("0")) return 0L;
        long multiplier = 1L;
        if (normalized.endsWith("KB")) { multiplier = 1_000L; normalized = normalized.substring(0, normalized.length() - 2); }
        else if (normalized.endsWith("MB")) { multiplier = 1_000_000L; normalized = normalized.substring(0, normalized.length() - 2); }
        else if (normalized.endsWith("GB")) { multiplier = 1_000_000_000L; normalized = normalized.substring(0, normalized.length() - 2); }
        else if (normalized.endsWith("TB")) { multiplier = 1_000_000_000_000L; normalized = normalized.substring(0, normalized.length() - 2); }
        return Math.multiplyExact(Long.parseLong(normalized.trim()), multiplier);
    }

    private static List<Backup> readBackups(Path path) throws IOException {
        List<Backup> backups = new ArrayList<>();
        try (BufferedReader reader = Files.newBufferedReader(path, StandardCharsets.UTF_8)) {
            String line;
            boolean header = false;
            while ((line = reader.readLine()) != null) {
                String trimmed = line.trim();
                if (trimmed.isEmpty() || trimmed.startsWith("#")) continue;
                if (!header) { header = true; if (trimmed.toLowerCase(Locale.ROOT).startsWith("path,")) continue; }
                List<String> fields = splitCsv(trimmed);
                if (fields.size() < 5) continue;
                backups.add(new Backup(fields.get(0), parseInstant(fields.get(1)), Long.parseLong(fields.get(2)), fields.get(3), fields.get(4)));
            }
        }
        if (backups.isEmpty()) throw new IllegalArgumentException("no backups found");
        backups.sort(Comparator.comparing(Backup::timestamp).reversed());
        return backups;
    }

    private static List<String> splitCsv(String line) {
        List<String> fields = new ArrayList<>();
        StringBuilder current = new StringBuilder();
        boolean quoted = false;
        for (int i = 0; i < line.length(); i++) {
            char c = line.charAt(i);
            if (c == '"') quoted = !quoted;
            else if (c == ',' && !quoted) { fields.add(current.toString().trim()); current.setLength(0); }
            else current.append(c);
        }
        fields.add(current.toString().trim());
        return fields;
    }

    private static Instant parseInstant(String value) {
        try { return Instant.parse(value); }
        catch (DateTimeParseException ex) { return LocalDate.parse(value).atStartOfDay().toInstant(ZoneOffset.UTC); }
    }

    private static List<Decision> optimize(List<Backup> backups, int daily, int weekly, int monthly, int yearly, long budgetBytes) {
        Set<String> keepPaths = new HashSet<>();
        Map<String, Integer> buckets = new HashMap<>();
        for (Backup backup : backups) {
            LocalDate day = backup.timestamp().atZone(ZoneOffset.UTC).toLocalDate();
            keepByBucket(backup, keepPaths, buckets, "D:" + day, daily, "daily");
            keepByBucket(backup, keepPaths, buckets, "W:" + day.getYear() + "-" + day.get(java.time.temporal.WeekFields.ISO.weekOfWeekBasedYear()), weekly, "weekly");
            keepByBucket(backup, keepPaths, buckets, "M:" + day.getYear() + "-" + day.getMonthValue(), monthly, "monthly");
            keepByBucket(backup, keepPaths, buckets, "Y:" + day.getYear(), yearly, "yearly");
        }
        if (!backups.isEmpty()) keepPaths.add(backups.get(0).path());

        long keptBytes = 0L;
        List<Decision> decisions = new ArrayList<>();
        for (Backup backup : backups) {
            List<String> reasons = new ArrayList<>();
            boolean keep = keepPaths.contains(backup.path());
            if (Duration.between(backup.timestamp(), Instant.now()).toDays() <= 1) { keep = true; reasons.add("latest safety window"); }
            if (keep) reasons.add("retention bucket selected");
            if (keep && budgetBytes > 0 && keptBytes + backup.sizeBytes() > budgetBytes) {
                decisions.add(new Decision(backup, "MOVE_TO_COLD_OR_DELETE_AFTER_VERIFICATION", List.of("storage budget pressure")));
            } else if (keep) {
                keptBytes += backup.sizeBytes();
                decisions.add(new Decision(backup, "KEEP", reasons));
            } else {
                decisions.add(new Decision(backup, "DELETE_AFTER_CHECKSUM_AND_RESTORE_TEST", List.of("outside retention horizon")));
            }
        }
        return decisions;
    }

    private static void keepByBucket(Backup backup, Set<String> keepPaths, Map<String, Integer> buckets, String key, int limit, String label) {
        if (limit <= 0) return;
        int count = buckets.getOrDefault(label, 0);
        if (!buckets.containsKey(key) && count < limit) {
            keepPaths.add(backup.path());
            buckets.put(key, 1);
            buckets.put(label, count + 1);
        }
    }

    private static String esc(String value) {
        return value.replace("\\", "\\\\").replace("\"", "\\\"");
    }

    private static void emitJson(List<Decision> decisions) {
        System.out.println("{");
        System.out.println("  \"algorithm\": \"BackupHorizon\",");
        System.out.println("  \"decisions\": [");
        for (int i = 0; i < decisions.size(); i++) {
            Decision d = decisions.get(i);
            Backup b = d.backup();
            System.out.println("    {");
            System.out.println("      \"path\": \"" + esc(b.path()) + "\",");
            System.out.println("      \"timestamp\": \"" + b.timestamp() + "\",");
            System.out.println("      \"size_bytes\": " + b.sizeBytes() + ",");
            System.out.println("      \"tier\": \"" + esc(b.tier()) + "\",");
            System.out.println("      \"action\": \"" + esc(d.action()) + "\",");
            System.out.println("      \"reasons\": [");
            for (int r = 0; r < d.reasons().size(); r++) {
                System.out.print("        \"" + esc(d.reasons().get(r)) + "\"");
                System.out.println(r + 1 == d.reasons().size() ? "" : ",");
            }
            System.out.println("      ]");
            System.out.println("    }" + (i + 1 == decisions.size() ? "" : ","));
        }
        System.out.println("  ]");
        System.out.println("}");
    }
}

/* End of file. © 2026 Devin B. Royal. All rights reserved. */
