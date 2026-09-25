/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
import org.biojava.nbio.core.sequence.DNASequence;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

@Service
public class BioService {
    private static final Logger logger = LoggerFactory.getLogger(BioService.class);

    public void fuseBioData(String dnaString) {
        try {
            DNASequence seq = new DNASequence(dnaString);
            logger.info("Bio data fused: {}", seq.getSequenceAsString());
        } catch (Exception e) {
            logger.error("Fusion failed", e);
            throw new RuntimeException("Failed", e);
        }
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
