/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
import org.neo4j.driver.Driver;
import org.neo4j.driver.Session;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

@Service
public class EchoService {
    private static final Logger logger = LoggerFactory.getLogger(EchoService.class);

    private final Driver neo4jDriver;

    @Autowired
    public EchoService(Driver neo4jDriver) {
        this.neo4jDriver = neo4jDriver;
    }

    public void analyzeEchoChamber(String data) {
        try (Session session = neo4jDriver.session()) {
            session.run("CREATE (n:Echo {data: $data})", java.util.Map.of("data", data));
            logger.info("Echo chamber analysis completed.");
        } catch (Exception e) {
            logger.error("Failed to analyze echo chamber", e);
            throw new RuntimeException("Analysis failed", e);
        }
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
