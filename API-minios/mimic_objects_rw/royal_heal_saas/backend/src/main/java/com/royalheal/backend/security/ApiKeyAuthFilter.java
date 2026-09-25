package com.royalheal.backend.security;
import com.royalheal.backend.auth.ApiKeyStore;
import jakarta.servlet.*;
import jakarta.servlet.http.*;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;
import java.io.IOException;
@Component
public class ApiKeyAuthFilter extends OncePerRequestFilter {
    private final ApiKeyStore apiKeyStore;
    public ApiKeyAuthFilter(ApiKeyStore apiKeyStore) { this.apiKeyStore = apiKeyStore; }
    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws IOException, ServletException {
        String path = request.getRequestURI();
        if (path.startsWith("/actuator/health") || path.equals("/api/health")) { chain.doFilter(request, response); return; }
        String apiKey = request.getHeader("X-API-Key");
        if (apiKey == null || apiKey.isBlank() || apiKeyStore.validate(apiKey).isEmpty()) {
            response.sendError(HttpStatus.UNAUTHORIZED.value(), "Invalid or missing API key");
            return;
        }
        chain.doFilter(request, response);
    }
}
