// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

import java.io.BufferedReader;
import java.io.FileReader;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;

public final class PriorityForge {
    private record Task(String id, String title, double urgency, double value, double risk, double effort, double ageDays, int blockers) {}
    private record Ranked(Task task, double score) {}

    private static double clamp(double value, double min, double max) {
        return Math.max(min, Math.min(max, value));
    }

    private static double score(Task t) {
        double effortPenalty = Math.log1p(Math.max(0.0, t.effort())) * 1.4;
        double dependencyPressure = Math.min(4.0, t.blockers() * 0.8);
        double aging = Math.min(3.0, Math.log1p(Math.max(0.0, t.ageDays())) * 0.9);
        return clamp(t.urgency() * 2.2 + t.value() * 2.0 + t.risk() * 1.7 + dependencyPressure + aging - effortPenalty, 0.0, 100.0);
    }

    private static List<Task> readCsv(String path) throws Exception {
        List<Task> tasks = new ArrayList<>();
        try (BufferedReader reader = new BufferedReader(new FileReader(path))) {
            String line;
            int row = 0;
            while ((line = reader.readLine()) != null) {
                row++;
                if (row == 1 && line.toLowerCase().startsWith("id,")) {
                    continue;
                }
                if (line.isBlank()) {
                    continue;
                }
                String[] p = line.split(",", -1);
                if (p.length != 8) {
                    throw new IllegalArgumentException("row " + row + " must have 8 CSV columns");
                }
                tasks.add(new Task(p[0].trim(), p[1].trim(), Double.parseDouble(p[2]), Double.parseDouble(p[3]), Double.parseDouble(p[4]), Double.parseDouble(p[5]), Double.parseDouble(p[6]), Integer.parseInt(p[7].trim())));
            }
        }
        return tasks;
    }

    public static void main(String[] args) throws Exception {
        String input = null;
        int top = 10;
        for (int i = 0; i < args.length; i++) {
            if ("--input".equals(args[i]) && i + 1 < args.length) input = args[++i];
            else if ("--top".equals(args[i]) && i + 1 < args.length) top = Integer.parseInt(args[++i]);
            else if ("--help".equals(args[i])) {
                System.out.println("Usage: priority_forge --input tasks.csv [--top 10]\nCSV: id,title,urgency,value,risk,effort,age_days,blockers");
                return;
            }
        }
        if (input == null) {
            throw new IllegalArgumentException("--input is required");
        }
        List<Ranked> ranked = new ArrayList<>();
        for (Task t : readCsv(input)) {
            ranked.add(new Ranked(t, score(t)));
        }
        ranked.sort(Comparator.comparingDouble(Ranked::score).reversed().thenComparing(r -> r.task().id()));
        System.out.println("{\"algorithm\":\"priority_forge\",\"ranked\":[");
        for (int i = 0; i < Math.min(top, ranked.size()); i++) {
            Ranked r = ranked.get(i);
            System.out.printf("%s{\"rank\":%d,\"id\":\"%s\",\"title\":\"%s\",\"score\":%.3f}", i == 0 ? "" : ",", i + 1, esc(r.task().id()), esc(r.task().title()), r.score());
            System.out.println();
        }
        System.out.println("]}");
    }

    private static String esc(String value) {
        return value.replace("\\", "\\\\").replace("\"", "\\\"");
    }
}

// End of file. © 2026 Devin B. Royal. All rights reserved.
