// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

#include <algorithm>
#include <iostream>
#include <regex>
#include <set>
#include <sstream>
#include <string>
#include <vector>

static std::vector<std::string> strings(const std::string& input) {
    std::regex q("\"([^\"]+)\"");
    std::vector<std::string> out;
    for (auto it = std::sregex_iterator(input.begin(), input.end(), q); it != std::sregex_iterator(); ++it) {
        std::string s = (*it)[1].str();
        if (s != "changed" && s != "dependencies") out.push_back(s);
    }
    return out;
}

int main() {
    std::ostringstream ss;
    ss << std::cin.rdbuf();
    std::vector<std::string> toks = strings(ss.str());
    std::set<std::string> changed;
    std::vector<std::pair<std::string, std::string>> edges;
    for (size_t i = 0; i < toks.size(); ++i) {
        if (i < 2) changed.insert(toks[i]);
        else if (i + 1 < toks.size()) edges.push_back({toks[i], toks[++i]});
    }
    std::set<std::string> impacted = changed;
    bool grew = true;
    while (grew) {
        grew = false;
        for (auto& e : edges) {
            if (impacted.count(e.second) && !impacted.count(e.first)) {
                impacted.insert(e.first);
                grew = true;
            }
        }
    }
    std::cout << "{\"algorithm\":\"RippleDependencyImpactEstimator\",\"impacted\":[";
    bool first = true;
    for (const auto& x : impacted) {
        if (!first) std::cout << ",";
        std::cout << "\"" << x << "\"";
        first = false;
    }
    std::cout << "],\"count\":" << impacted.size() << ",\"method\":\"reverse_dependency_closure\"}\n";
    return 0;
}

// End of file. © 2026 Devin B. Royal. All rights reserved.
