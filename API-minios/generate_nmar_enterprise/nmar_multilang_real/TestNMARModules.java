// © 2025 Devin B. Royal. All rights reserved.

import org.junit.Test;
import static org.junit.Assert.*;
import nmar.TopologyMesh.TopologyMesh;

public class TestNMARModules {
    @Test
    public void testTopologyMesh() {
        TopologyMesh m = new TopologyMesh();
        m.execute();
        assertNotNull(m);
    }
}
