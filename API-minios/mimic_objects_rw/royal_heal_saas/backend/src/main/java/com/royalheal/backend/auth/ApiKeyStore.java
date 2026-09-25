package com.royalheal.backend.auth;
import com.royalheal.backend.model.ApiKey;
import org.springframework.stereotype.Component;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.*;
import java.util.concurrent.ConcurrentHashMap;
@Component
public class ApiKeyStore {
    private final Map<String,ApiKey> store = new ConcurrentHashMap<>();
    public void addKey(String rawKey, String owner) {
        String hashed = hash(rawKey);
        store.put(hashed, new ApiKey(hashed, hashed, owner, true));
    }
    public Optional<ApiKey> validate(String rawKey) {
        String hashed = hash(rawKey);
        ApiKey key = store.get(hashed);
        return (key != null && key.isActive()) ? Optional.of(key) : Optional.empty();
    }
    private String hash(String input) {
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            return Base64.getEncoder().encodeToString(md.digest(input.getBytes(StandardCharsets.UTF_8)));
        } catch(Exception e) { throw new RuntimeException(e); }
    }
}
