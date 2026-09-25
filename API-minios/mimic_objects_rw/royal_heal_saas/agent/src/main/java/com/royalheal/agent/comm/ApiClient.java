/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */
package com.royalheal.agent.comm;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.apache.hc.client5.http.classic.methods.HttpPost;
import org.apache.hc.client5.http.impl.classic.CloseableHttpClient;
import org.apache.hc.client5.http.impl.classic.CloseableHttpResponse;
import org.apache.hc.client5.http.impl.classic.HttpClients;
import org.apache.hc.core5.http.io.entity.StringEntity;
import org.apache.hc.core5.http.io.entity.EntityUtils;
import java.util.Map;

public class ApiClient {
    private final String baseUrl;
    private final String apiKey;
    private final ObjectMapper mapper = new ObjectMapper();

    public ApiClient(String baseUrl, String apiKey) {
        this.baseUrl = baseUrl;
        this.apiKey = apiKey;
    }

    public Map<String, Object> requestHeal(String metadata) throws Exception {
        try (CloseableHttpClient client = HttpClients.createDefault()) {
            HttpPost post = new HttpPost(baseUrl + "/api/heal");
            post.setHeader("X-API-Key", apiKey);
            post.setHeader("Content-Type", "application/json");
            post.setEntity(new StringEntity(metadata));

            try (CloseableHttpResponse resp = client.execute(post)) {
                int status = resp.getCode();
                if (status >= 200 && status < 300) {
                    String json = EntityUtils.toString(resp.getEntity());
                    return mapper.readValue(json, Map.class);
                } else {
                    String errorBody = EntityUtils.toString(resp.getEntity());
                    throw new RuntimeException("Backend returned HTTP " + status + ": " + errorBody);
                }
            }
        }
    }

    public void streamLogs(String jobId, String message) {
        System.out.printf("[%s] LOG: %s%n", jobId, message);
    }
}
/*
 * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
 */