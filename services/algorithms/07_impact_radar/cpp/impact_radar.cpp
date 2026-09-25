/*
Copyright (c) 2026 Devin B. Royal. All rights reserved.
Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
Proprietary and confidential.
*/

#include <algorithm>
#include <cctype>
#include <fstream>
#include <iostream>
#include <map>
#include <queue>
#include <set>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

static std::string trim(const std::string& value) {
    size_t start = 0;
    while (start < value.size() && std::isspace(static_cast<unsigned char>(value[start]))) start++;
    size_t end = value.size();
    while (end > start && std::isspace(static_cast<unsigned char>(value[end - 1]))) end--;
    return value.substr(start, end - start);
}

static std::string escape_json(const std::string& value) {
    std::ostringstream out;
    for (char c : value) {
        switch (c) {
            case '\\': out << "\\\\"; break;
            case '"': out << "\\\""; break;
            case '\n': out << "\\n"; break;
            case '\r': out << "\\r"; break;
            case '\t': out << "\\t"; break;
            default: out << c; break;
        }
    }
    return out.str();
}

static std::map<std::string, std::vector<std::string>> read_graph(const std::string& path) {
    std::ifstream file(path);
    if (!file) throw std::runtime_error("cannot open graph file: " + path);
    std::map<std::string, std::vector<std::string>> graph;
    std::string line;
    while (std::getline(file, line)) {
        line = trim(line);
        if (line.empty() || line[0] == '#') continue;
        size_t arrow = line.find("->");
        if (arrow == std::string::npos) continue;
        std::string from = trim(line.substr(0, arrow));
        std::string to = trim(line.substr(arrow + 2));
        if (!from.empty() && !to.empty()) graph[from].push_back(to);
    }
    for (auto& pair : graph) {
        std::sort(pair.second.begin(), pair.second.end());
        pair.second.erase(std::unique(pair.second.begin(), pair.second.end()), pair.second.end());
    }
    return graph;
}

static std::vector<std::string> read_changed(const std::string& path) {
    std::ifstream file(path);
    if (!file) throw std::runtime_error("cannot open changed file: " + path);
    std::vector<std::string> changed;
    std::string line;
    while (std::getline(file, line)) {
        line = trim(line);
        if (line.empty() || line[0] == '#') continue;
        changed.push_back(line);
    }
    if (changed.empty()) throw std::runtime_error("changed file has no modules");
    return changed;
}

struct NodeImpact {
    std::string node;
    int distance;
    std::string via;
};

static std::vector<NodeImpact> analyze(const std::map<std::string, std::vector<std::string>>& graph, const std::vector<std::string>& changed) {
    std::queue<NodeImpact> queue;
    std::map<std::string, NodeImpact> best;
    for (const auto& node : changed) {
        NodeImpact item{node, 0, "changed"};
        queue.push(item);
        best[node] = item;
    }
    while (!queue.empty()) {
        NodeImpact current = queue.front();
        queue.pop();
        auto found = graph.find(current.node);
        if (found == graph.end()) continue;
        for (const auto& next : found->second) {
            if (!best.count(next) || current.distance + 1 < best[next].distance) {
                NodeImpact impact{next, current.distance + 1, current.node};
                best[next] = impact;
                queue.push(impact);
            }
        }
    }
    std::vector<NodeImpact> impacts;
    for (const auto& pair : best) impacts.push_back(pair.second);
    std::sort(impacts.begin(), impacts.end(), [](const NodeImpact& a, const NodeImpact& b) {
        if (a.distance != b.distance) return a.distance < b.distance;
        return a.node < b.node;
    });
    return impacts;
}

static void usage() {
    std::cerr << "ImpactRadar — dependency impact analyzer\n";
    std::cerr << "Usage: impact_radar --graph graph.txt --changed changed.txt\n";
    std::cerr << "Graph format: dependency -> dependent\n";
}

int main(int argc, char** argv) {
    try {
        std::string graph_path;
        std::string changed_path;
        for (int i = 1; i < argc; ++i) {
            std::string arg = argv[i];
            if (arg == "--help" || arg == "-h") { usage(); return 0; }
            if ((arg == "--graph" || arg == "-g") && i + 1 < argc) { graph_path = argv[++i]; continue; }
            if ((arg == "--changed" || arg == "-c") && i + 1 < argc) { changed_path = argv[++i]; continue; }
            throw std::runtime_error("unknown or incomplete argument: " + arg);
        }
        if (graph_path.empty() || changed_path.empty()) { usage(); return 2; }
        auto graph = read_graph(graph_path);
        auto changed = read_changed(changed_path);
        auto impacts = analyze(graph, changed);
        std::cout << "{\n";
        std::cout << "  \"algorithm\": \"ImpactRadar\",\n";
        std::cout << "  \"impacted\": [\n";
        for (size_t i = 0; i < impacts.size(); ++i) {
            const auto& impact = impacts[i];
            std::cout << "    {\"module\": \"" << escape_json(impact.node) << "\", \"distance\": " << impact.distance << ", \"via\": \"" << escape_json(impact.via) << "\"}";
            std::cout << (i + 1 == impacts.size() ? "\n" : ",\n");
        }
        std::cout << "  ]\n";
        std::cout << "}\n";
        return 0;
    } catch (const std::exception& ex) {
        std::cerr << "ImpactRadar error: " << ex.what() << "\n";
        return 1;
    }
}

/* End of file. © 2026 Devin B. Royal. All rights reserved. */
