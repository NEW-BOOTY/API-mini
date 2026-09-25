// Copyright (c) 2026 Devin B. Royal. All rights reserved. Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited. Proprietary and confidential.
import java.time.*;
import java.time.temporal.ChronoUnit;
import java.util.*;

public class RetentionPlanner {
    static class Item {
        String name; Instant ts; long size;
        Item(String n, Instant t, long s){name=n;ts=t;size=s;}
    }
    public static List<String> plan(List<Item> items, int keepDaily, int keepWeekly, long maxBytes) {
        Instant now = Instant.now();
        Map<String, Item> keep = new HashMap<>();
        long total = 0;
        for(Item it : items) {
            long age = ChronoUnit.DAYS.between(it.ts, now);
            String bucket = age < keepDaily? "d"+age : age < keepWeekly*7? "w"+(age/7) : "m"+(age/30);
            if(!keep.containsKey(bucket) || it.ts.isAfter(keep.get(bucket).ts)) {
                keep.put(bucket, it);
            }
        }
        List<String> toKeep = new ArrayList<>();
        for(Item it : keep.values()) {
            if(total + it.size <= maxBytes) {
                total += it.size; toKeep.add(it.name);
            }
        }
        return toKeep;
    }
    public static void main(String[] args) {
        System.out.println("RetentionPlanner: see API wrapper");
    }
}
// End of file. © 2026 Devin B. Royal. All rights reserved.
