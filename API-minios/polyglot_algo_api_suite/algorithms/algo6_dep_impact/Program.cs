// Copyright (c) 2026 Devin B. Royal. All rights reserved. Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited. Proprietary and confidential.
using System;
using System.Collections.Generic;
using System.Text.Json;

class Program {
    static Dictionary<string, List<string>> graph = new();
    static HashSet<string> visited = new();

    static void Dfs(string node, ref int count) {
        if(!graph.ContainsKey(node) || visited.Contains(node)) return;
        visited.Add(node);
        count++;
        foreach(var n in graph[node]) Dfs(n, ref count);
    }

    static void Main(string[] args) {
        var json = Console.In.ReadToEnd();
        var input = JsonSerializer.Deserialize<Dictionary<string, object>>(json);
        graph = JsonSerializer.Deserialize<Dictionary<string, List<string>>>(input["graph"].ToString());
        var target = input["target"].ToString();
        int impact = 0;
        visited.Clear();
        Dfs(target, ref impact);
        Console.WriteLine(JsonSerializer.Serialize(new { target, impacted_count = impact - 1 }));
    }
}
// End of file. © 2026 Devin B. Royal. All rights reserved.
