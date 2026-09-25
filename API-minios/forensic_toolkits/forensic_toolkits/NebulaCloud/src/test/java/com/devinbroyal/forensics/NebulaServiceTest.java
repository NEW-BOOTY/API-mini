/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class NebulaServiceTest {
    @Test
    void testHarvest() {
        NebulaService service = new NebulaService();
        service.harvestCloudData("AWS");  // No exception means pass
        assertTrue(true);
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
