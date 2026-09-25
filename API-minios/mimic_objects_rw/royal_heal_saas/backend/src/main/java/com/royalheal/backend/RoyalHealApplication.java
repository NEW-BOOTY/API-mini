/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.backend;

import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.context.annotation.Bean;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.scheduling.annotation.EnableAsync;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.web.client.RestTemplate;

@SpringBootApplication
@EnableAsync
@EnableScheduling
public class RoyalHealApplication {

    private static final Logger log = LoggerFactory.getLogger(RoyalHealApplication.class);

    public static void main(String[] args) {
        SpringApplication app = new SpringApplication(RoyalHealApplication.class);
        app.setBanner((environment, sourceClass, out) -> {
            out.println("""
                 ╔══════════════════════════════════════════════╗
                 ║         Royal Heal SaaS - Production        ║
                 ║    Copyright © Devin B. Royal              ║
                 ║    Healing systems with precision.         ║
                 ╚══════════════════════════════════════════════╝
                """);
        });
        app.run(args);
    }

    // ---- MeterRegistry so HealMetrics works ----
    @Bean
    public MeterRegistry meterRegistry() {
        return new SimpleMeterRegistry();
    }

    // ---- Hardened RestTemplate (no builder‑timeout method, uses factory instead) ----
    @Bean
    public RestTemplate restTemplate() {
        SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(5000);  // 5 seconds
        factory.setReadTimeout(10000);    // 10 seconds
        return new RestTemplate(factory);
    }
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */