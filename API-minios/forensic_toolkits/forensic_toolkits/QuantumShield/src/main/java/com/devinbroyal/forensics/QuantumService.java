/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
import org.bouncycastle.crypto.AsymmetricCipherKeyPair;
import org.bouncycastle.pqc.crypto.crystals.kyber.KyberKeyGenerationParameters;
import org.bouncycastle.pqc.crypto.crystals.kyber.KyberKeyPairGenerator;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

@Service
public class QuantumService {
    private static final Logger logger = LoggerFactory.getLogger(QuantumService.class);

    public AsymmetricCipherKeyPair generatePQKeyPair() {
        try {
            KyberKeyPairGenerator kpg = new KyberKeyPairGenerator();
            kpg.init(new KyberKeyGenerationParameters(new java.security.SecureRandom(), KyberKeyGenerationParameters.KYBER768));
            AsymmetricCipherKeyPair kp = kpg.generateKeyPair();
            logger.info("Post-quantum key pair generated.");
            return kp;
        } catch (Exception e) {
            logger.error("Failed to generate PQ key pair", e);
            throw new RuntimeException("Key generation failed", e);
        }
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
