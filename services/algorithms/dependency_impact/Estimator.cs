// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

using System;
using System.Collections.Generic;
using System.Linq;

public static class ImpactEstimator
{
    public record Node(string Id, double Weight = 1.0);
    public record Edge(string From, string To, double Factor = 0.5);
    public record Graph(Dictionary<string, Node> Nodes, List<Edge> Edges);

    public static Dictionary<string, double> Estimate(Graph graph, string changeNode, double initialImpact = 1.0)
    {
        var impacts = new Dictionary<string, double>();
        var adj = new Dictionary<string, List<(string target, double factor)>>();
        foreach (var edge in graph.Edges)
        {
            if (!adj.ContainsKey(edge.From)) adj[edge.From] = new();
            adj[edge.From].Add((edge.To, edge.Factor));
        }

        var queue = new Queue<(string node, double impact)>();
        queue.Enqueue((changeNode, initialImpact));
        impacts[changeNode] = initialImpact;

        while (queue.Count > 0)
        {
            var (current, currentImpact) = queue.Dequeue();
            if (adj.TryGetValue(current, out var neighbors))
            {
                foreach (var (next, factor) in neighbors)
                {
                    double newImpact = currentImpact * factor;
                    if (!impacts.ContainsKey(next) || impacts[next] < newImpact)
                    {
                        impacts[next] = newImpact;
                        queue.Enqueue((next, newImpact));
                    }
                }
            }
        }

        return impacts;
    }
}
// End of file. © 2026 Devin B. Royal. All rights reserved.
