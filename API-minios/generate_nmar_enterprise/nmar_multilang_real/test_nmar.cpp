// © 2025 Devin B. Royal. All rights reserved.

#include "TopologyMesh/TopologyMesh.cpp"
#include <cassert>

int main() {
    TopologyMesh m;
    m.execute();
    assert(!m.state["nodes"].empty());
    return 0;
}
