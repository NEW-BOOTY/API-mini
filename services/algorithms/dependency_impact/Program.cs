// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

using System.Text.Json;
using System.Text.Json.Serialization;

var builder = WebApplication.CreateBuilder(args);
var app = builder.Build();

string? licenseFile = Environment.GetEnvironmentVariable("SUITE_ROOT") + "/config/license.key";
Func<HttpContext, bool> checkLicense = (context) =>
{
    string? key = context.Request.Headers["license-key"].FirstOrDefault()
                  ?? Environment.GetEnvironmentVariable("LICENSE_KEY");
    if (string.IsNullOrEmpty(key)) return false;
    if (!File.Exists(licenseFile)) return false;
    return File.ReadAllText(licenseFile).Trim() == key;
};

app.MapGet("/health", () => Results.Json(new { status = "healthy" }));

app.MapPost("/estimate", (HttpContext context, Graph graph, string changeNode, double initialImpact) =>
{
    if (!checkLicense(context))
        return Results.Json(new { error = "Invalid license" }, statusCode: 403);

    var result = ImpactEstimator.Estimate(graph, changeNode, initialImpact);
    return Results.Json(result);
});

app.Run();

public record Graph(Dictionary<string, ImpactEstimator.Node> Nodes, List<ImpactEstimator.Edge> Edges);
public record EstimateRequest(Graph Graph, string ChangeNode, double InitialImpact = 1.0);

// End of file. © 2026 Devin B. Royal. All rights reserved.
