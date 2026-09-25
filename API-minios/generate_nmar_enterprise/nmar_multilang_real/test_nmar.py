# © 2025 Devin B. Royal. All rights reserved.

import unittest
from TopologyMesh.TopologyMesh import TopologyMesh
from ModalityFusion.ModalityFusion import ModalityFusion
from MetaReasoning.MetaReasoning import MetaReasoning
from MemoryAnchor.MemoryAnchor import MemoryAnchor
from AdaptiveEngine.AdaptiveEngine import AdaptiveEngine

class TestNMARModules(unittest.TestCase):
    def test_topology(self):
        m = TopologyMesh()
        m.execute()
        self.assertIn('nodes', m.state)

    def test_fusion(self):
        m = ModalityFusion()
        m.execute()
        self.assertEqual(m.state['fusion'], "Text + Image + Audio → Unified Embedding")

    def test_meta(self):
        m = MetaReasoning()
        m.execute()
        self.assertLess(m.state['score'], 1.0)

    def test_memory(self):
        m = MemoryAnchor()
        m.execute()
        self.assertIn("2025", m.state['memory'])

    def test_adaptive(self):
        m = AdaptiveEngine()
        m.execute()
        self.assertIn("Few-shot", m.state['learning'])

if __name__ == '__main__':
    unittest.main()
