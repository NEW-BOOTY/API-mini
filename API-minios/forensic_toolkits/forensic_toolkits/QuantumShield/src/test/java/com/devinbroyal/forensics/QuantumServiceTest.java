/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class QuantumServiceTest {
    @Test
    void testGenerateKeyPair() {
        QuantumService service = new QuantumService();
        assertNotNull(service.generatePQKeyPair());
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
