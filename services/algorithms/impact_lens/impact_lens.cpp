// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

#include <algorithm>
#include <fstream>
#include <iostream>
#include <map>
#include <queue>
#include <set>
#include <sstream>
#include <string>
#include <vector>

static std::vector<std::string> split(const std::string& s, char delim) {
    std::vector<std::string> out;
    std::stringstream ss(s);
    std::string item;
    while (std::getline(ss, item, delim)) {
        if (!item.empty()) out.push_back(item);
    }
    return out;
}

static std::string esc(std::string s) {
    std::string out;
    for (char c : s) {
        if (c == '"' || c == '\\') out.push_back('\\');
        out.push_back(c);
    }
    return out;
}

int main(int argc, char** argv) {
    std::string input, changed;
    int depth = 4;
    for (int i = 1; i < argc; ++i) {
        std::string a = argv[i];
        if (a == "--input" && i + 1 < argc) input = argv[++i];
        else if (a == "--changed" && i + 1 < argc) changed = argv[++i];
        else if (a == "--depth" && i + 1 < argc) depth = std::stoi(argv[++i]);
        else if (a == "--help") {
            std::cout << "Usage: impact_lens --input graph.csv --changed node[,node] [--depth 4]\nCSV: source,target,weight\n";
            return 0;
        }
    }
    if (input.empty() || changed.empty()) {
        std::cerr << "--input and --changed are required\n";
        return 2;
    }
    std::ifstream file(input);
    if (!file) {
        std::cerr << "failed to open input\n";
        return 2;
    }
    std::map<std::string, std::vector<std::pair<std::string, double>>> reverseGraph;
    std::string line;
    int row = 0;
    while (std::getline(file, line)) {
        row++;
        if (row == 1 && line.rfind("source,", 0) == 0) continue;
        auto parts = split(line, ',');
        if (parts.size() >= 2) {
            double weight = parts.size() >= 3 ? std::stod(parts[2]) : 1.0;
            reverseGraph[parts[1]].push_back({parts[0], weight});
        }
    }
    std::map<std::string, double> risk;
    std::queue<std::pair<std::string, int>> q;
    for (const auto& node : split(changed, ',')) {
        risk[node] = 1.0;
        q.push({node, 0});
    }
    while (!q.empty()) {
        auto [node, d] = q.front();
        q.pop();
        if (d >= depth) continue;
        for (const auto& edge : reverseGraph[node]) {
            double propagated = risk[node] * edge.second * (1.0 / (d + 2));
            if (propagated > risk[edge.first]) {
                risk[edge.first] = propagated;
                q.push({edge.first, d + 1});
            }
        }
    }
    std::vector<std::pair<std::string, double>> ranked(risk.begin(), risk.end());
    std::sort(ranked.begin(), ranked.end(), [](auto& a, auto& b) {
        if (a.second == b.second) return a.first < b.first;
        return a.second > b.second;
    });
    std::cout << "{\"algorithm\":\"impact_lens\",\"impacted\":[";
    for (size_t i = 0; i < ranked.size(); ++i) {
        if (i) std::cout << ",";
        std::cout << "{\"node\":\"" << esc(ranked[i].first) << "\",\"risk\":" << ranked[i].second << "}";
    }
    std::cout << "]}\n";
    return 0;
}

// End of file. © 2026 Devin B. Royal. All rights reserved.
