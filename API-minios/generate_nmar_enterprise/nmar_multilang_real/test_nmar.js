// © 2025 Devin B. Royal. All rights reserved.

const TopologyMesh = require('./TopologyMesh/TopologyMesh');

test('TopologyMesh executes and sets state', () => {
    const m = new TopologyMesh();
    m.execute();
    expect(m.state.nodes).toContain("input");
});
