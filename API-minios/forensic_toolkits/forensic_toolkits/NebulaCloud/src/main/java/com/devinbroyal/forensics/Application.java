/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
import io.micronaut.runtime.Micronaut;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

public class Application {
    private static final Logger logger = LoggerFactory.getLogger(Application.class);

    public static void main(String[] args) {
        try {
            logger.info("Starting Micronaut application...");
            Micronaut.run(Application.class, args);
            logger.info("Application started.");
        } catch (Exception e) {
            logger.error("Failed to start", e);
            System.exit(1);
        }
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
