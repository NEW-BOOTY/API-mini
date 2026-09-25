// Copyright (c) 2024, Devin B. Royal. All Rights Reserved.
package com.devinbroyal.api;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cache.annotation.EnableCaching;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.task.TaskExecutor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.kafka.annotation.KafkaListener;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.kafka.listener.KafkaListenerErrorHandler;
import org.springframework.scheduling.annotation.EnableAsync;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.stereotype.Component;
import org.springframework.stereotype.Service;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.socket.config.annotation.EnableWebSocketMessageBroker;
import org.springframework.web.socket.config.annotation.StompEndpointRegistry;
import org.springframework.web.socket.config.annotation.WebSocketMessageBrokerConfigurer;
import org.springframework.web.socket.messaging.SessionConnectEvent;
import org.springframework.web.socket.messaging.SessionDisconnectEvent;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.messaging.simp.stomp.StompHeaderAccessor;
import org.springframework.context.event.EventListener;
import org.springframework.data.redis.connection.RedisConnectionFactory;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.data.redis.serializer.Jackson2JsonRedisSerializer;
import org.springframework.data.redis.serializer.StringRedisSerializer;
import org.springframework.cache.CacheManager;
import org.springframework.cache.annotation.Cacheable;
import org.springframework.cache.annotation.CacheEvict;
import org.springframework.cache.interceptor.SimpleKeyGenerator;
import org.springframework.cache.redis.RedisCacheConfiguration;
import org.springframework.cache.redis.RedisCacheManager;
import org.springframework.kafka.support.Acknowledgment;
import org.springframework.kafka.support.ConsumerRecord;
import org.springframework.validation.annotation.Validated;
import javax.annotation.PostConstruct;
import javax.validation.Valid;
import javax.validation.constraints.NotBlank;
import javax.validation.constraints.NotNull;
import javax.validation.constraints.Size;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ConcurrentHashMap;
import java.util.stream.Collectors;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.boot.actuate.metrics.MeterRegistry;
import io.micrometer.core.instrument.Counter;
import io.micrometer.core.instrument.Timer;
import org.springframework.web.socket.WebSocketSession;

@SpringBootApplication
@EnableCaching
@EnableScheduling
@EnableWebSocketMessageBroker
@EnableAsync
public class InfiniteEquationApiApplication {

    private static final Logger logger = LoggerFactory.getLogger(InfiniteEquationApiApplication.class);

    public static void main(String[] args) {
        SpringApplication.run(InfiniteEquationApiApplication.class, args);
    }

    // Configuration Classes
    @Configuration
    public class AsyncConfig {
        @Bean
        public TaskExecutor taskExecutor() {
            ThreadPoolTaskExecutor executor = new ThreadPoolTaskExecutor();
            executor.setCorePoolSize(5);
            executor.setMaxPoolSize(10);
            executor.setQueueCapacity(100);
            executor.initialize();
            return executor;
        }
    }

    @Configuration
    @EnableWebSecurity
    public class SecurityConfig {
        @Autowired
        private JwtDecoder jwtDecoder;

        @Bean
        public SecurityFilterChain securityFilterChain(HttpSecurity http) throws Exception {
            http
                .authorizeHttpRequests(auth -> auth
                    .requestMatchers("/auth/**", "/health/**").permitAll()
                    .anyRequest().authenticated()
                )
                .oauth2ResourceServer(oauth2 -> oauth2.jwt(jwt -> jwt.decoder(jwtDecoder)))
                .csrf(csrf -> csrf.disable()); // Disable CSRF for stateless API
            return http.build();
        }

        @Bean
        public CorsConfigurationSource corsConfigurationSource() {
            CorsConfiguration configuration = new CorsConfiguration();
            configuration.setAllowedOrigins(List.of("https://trusted-origin.com"));
            configuration.setAllowedMethods(List.of("GET", "POST", "PUT", "DELETE"));
            configuration.setAllowedHeaders(List.of("*"));
            configuration.setAllowCredentials(true);
            UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
            source.registerCorsConfiguration("/**", configuration);
            return source;
        }

        @Bean
        public BCryptPasswordEncoder bCryptPasswordEncoder() {
            return new BCryptPasswordEncoder();
        }
    }

    @Configuration
    public class CacheConfig {
        @Bean
        public CacheManager cacheManager(RedisConnectionFactory connectionFactory) {
            RedisCacheConfiguration cacheConfig = RedisCacheConfiguration.defaultCacheConfig()
                .entryTtl(Duration.ofMinutes(10))
                .serializeKeysWith(RedisSerializationContext.SerializationPair.fromSerializer(new StringRedisSerializer()))
                .serializeValuesWith(RedisSerializationContext.SerializationPair.fromSerializer(
                    new Jackson2JsonRedisSerializer<>(Object.class)));
            return RedisCacheManager.builder(connectionFactory)
                .cacheDefaults(cacheConfig)
                .build();
        }

        @Bean
        public RedisTemplate<String, Object> redisTemplate(RedisConnectionFactory connectionFactory) {
            RedisTemplate<String, Object> template = new RedisTemplate<>();
            template.setConnectionFactory(connectionFactory);
            template.setKeySerializer(new StringRedisSerializer());
            template.setValueSerializer(new Jackson2JsonRedisSerializer<>(Object.class));
            template.setHashKeySerializer(new StringRedisSerializer());
            template.setHashValueSerializer(new Jackson2JsonRedisSerializer<>(Object.class));
            template.afterPropertiesSet();
            return template;
        }
    }

    @Configuration
    public class WebSocketConfig implements WebSocketMessageBrokerConfigurer {
        @Override
        public void registerStompEndpoints(StompEndpointRegistry registry) {
            registry.addEndpoint("/ws").setAllowedOriginPatterns("https://trusted-origin.com").withSockJS();
        }

        @Override
        public void configureMessageBroker(MessageBrokerRegistry registry) {
            registry.enableSimpleBroker("/topic");
            registry.setApplicationDestinationPrefixes("/app");
        }
    }

    // Data Models
    public record Data(@NotNull String id, @Size(min = 1, max = 1000) String content) {}
    public record ComputationRequest(@NotNull String data) {}
    public record ComputationResult(String result) {}
    public record ErrorResponse(int status, String error, String message, String timestamp) {}

    // Custom Exception
    public static class InvalidComputationRequestException extends RuntimeException {
        public InvalidComputationRequestException(String message) {
            super(message);
        }
    }

    // Services
    @Service
    public class DataService {
        public List<Data> findAll() {
            logger.info("Fetching all data from repository");
            // Simulate data retrieval
            return List.of(new Data("1", "Sample Data"));
        }

        public Data findById(String id) {
            logger.info("Fetching data with ID: {}", id);
            // Simulate data retrieval
            return new Data(id, "Sample Data for " + id);
        }
    }

    @Service
    public class DataCompressionService {
        @Async
        public CompletableFuture<Data> compressDataAsync(Data data) {
            logger.info("Compressing data with ID: {}", data.id());
            // Simulate compression
            return CompletableFuture.completedFuture(new Data(data.id(), data.content() + "_compressed"));
        }
    }

    @Service
    public class TuringMachineSimulator {
        public ComputationResult simulate(ComputationRequest request) {
            logger.info("Simulating computation for data: {}", request.data());
            // Simulate computation
            return new ComputationResult("Computed: " + request.data());
        }
    }

    @Service
    public class MachineLearningService {
        private final RestTemplate restTemplate;
        private final String mlModelEndpoint;

        public MachineLearningService(RestTemplate restTemplate,
                                     @Value("${ml.model.endpoint:http://localhost:8081/predict}") String mlModelEndpoint) {
            this.restTemplate = restTemplate;
            this.mlModelEndpoint = mlModelEndpoint;
        }

        public String predict(String input) {
            try {
                logger.info("Sending prediction request for input: {}", input);
                ResponseEntity<String> response = restTemplate.postForEntity(
                    mlModelEndpoint, new PredictionRequest(input), String.class);
                return response.getBody();
            } catch (Exception e) {
                logger.error("ML prediction failed: {}", e.getMessage());
                throw new RuntimeException("Prediction failed", e);
            }
        }
    }

    public record PredictionRequest(String input) {}

    @Service
    public class BlockchainService {
        public void init() {
            logger.info("Initializing blockchain service");
            // Simulate blockchain initialization
        }
    }

    @Service
    public class KafkaDataStreamer {
        public void stream(String data) {
            logger.info("Streaming data to Kafka: {}", data);
            // Simulate streaming
        }
    }

    @Service
    public class MqttMessageSubscriber {
        private final KafkaTemplate<String, String> kafkaTemplate;
        private final ObjectMapper objectMapper;

        public MqttMessageSubscriber(KafkaTemplate<String, String> kafkaTemplate, ObjectMapper objectMapper) {
            this.kafkaTemplate = kafkaTemplate;
            this.objectMapper = objectMapper;
        }

        public void init() {
            logger.info("Initializing MQTT subscriber");
            // Simulate MQTT initialization
        }
    }

    @Service
    public class InitializationService {
        private final BlockchainService blockchainService;
        private final MqttMessageSubscriber mqttMessageSubscriber;

        public InitializationService(BlockchainService blockchainService, MqttMessageSubscriber mqttMessageSubscriber) {
            this.blockchainService = blockchainService;
            this.mqttMessageSubscriber = mqttMessageSubscriber;
        }

        @PostConstruct
        public void init() {
            try {
                logger.info("Starting application initialization...");
                blockchainService.init();
                mqttMessageSubscriber.init();
                logger.info("Initialization completed successfully");
            } catch (Exception e) {
                logger.error("Initialization failed: {}", e.getMessage(), e);
                throw new RuntimeException("Failed to initialize application", e);
            }
        }
    }

    @Service
    public class KafkaConsumerService {
        private final KafkaDataStreamer kafkaDataStreamer;

        public KafkaConsumerService(KafkaDataStreamer kafkaDataStreamer) {
            this.kafkaDataStreamer = kafkaDataStreamer;
        }

        @KafkaListener(topics = "data-topic", groupId = "group_id",
                       errorHandler = "kafkaErrorHandler")
        public void listen(ConsumerRecord<String, String> record, Acknowledgment acknowledgment) {
            try {
                logger.info("Received Kafka message: {}", record.value());
                kafkaDataStreamer.stream(record.value());
                acknowledgment.acknowledge();
            } catch (Exception e) {
                logger.error("Error processing Kafka message: {}", record.value(), e);
                throw new RuntimeException("Failed to process Kafka message", e);
            }
        }

        @Bean
        public KafkaListenerErrorHandler kafkaErrorHandler() {
            return (message, exception) -> {
                logger.error("Kafka error: {}", exception.getMessage());
                return null; // Handle retries or dead-letter queue
            };
        }
    }

    // WebSocket Event Listener
    @Component
    public class WebSocketEventListener {
        private final SimpMessagingTemplate messagingTemplate;
        private final Map<String, WebSocketSession> activeSessions = new ConcurrentHashMap<>();

        public WebSocketEventListener(SimpMessagingTemplate messagingTemplate) {
            this.messagingTemplate = messagingTemplate;
        }

        @EventListener
        public void handleWebSocketConnect(SessionConnectEvent event) {
            StompHeaderAccessor accessor = StompHeaderAccessor.wrap(event.getMessage());
            String sessionId = accessor.getSessionId();
            activeSessions.put(sessionId, (WebSocketSession) event.getSource());
            messagingTemplate.convertAndSend("/topic/connected", "User connected: " + sessionId);
            logger.info("WebSocket session connected: {}", sessionId);
        }

        @EventListener
        public void handleWebSocketDisconnect(SessionDisconnectEvent event) {
            StompHeaderAccessor accessor = StompHeaderAccessor.wrap(event.getMessage());
            String sessionId = accessor.getSessionId();
            activeSessions.remove(sessionId);
            messagingTemplate.convertAndSend("/topic/disconnected", "User disconnected: " + sessionId);
            logger.info("WebSocket session disconnected: {}", sessionId);
        }
    }

    // Controllers
    @RestController
    @RequestMapping("/data")
    @Validated
    public class DataController {
        private final DataService dataService;
        private final DataCompressionService dataCompressionService;
        private final Counter requestCounter;
        private final Timer requestTimer;

        public DataController(DataService dataService, DataCompressionService dataCompressionService,
                              MeterRegistry meterRegistry) {
            this.dataService = dataService;
            this.dataCompressionService = dataCompressionService;
            this.requestCounter = meterRegistry.counter("api.data.requests.total");
            this.requestTimer = meterRegistry.timer("api.data.request.time");
        }

        /**
         * Retrieves all data from the data service.
         * @return A ResponseEntity containing the list of data.
         */
        @GetMapping("/all")
        public ResponseEntity<List<Data>> getAllData() {
            requestCounter.increment();
            return requestTimer.record(() -> {
                logger.info("Fetching all data");
                List<Data> dataList = dataService.findAll();
                logger.debug("Retrieved {} data items", dataList.size());
                return ResponseEntity.ok(dataList);
            });
        }

        /**
         * Compresses the provided data asynchronously.
         * @param data The data to compress.
         * @return A ResponseEntity containing the compressed data.
         */
        @CacheEvict(value = "data", key = "#data.id")
        @PostMapping("/compress")
        public CompletableFuture<ResponseEntity<Data>> compressData(@Valid @RequestBody Data data) {
            requestCounter.increment();
            return dataCompressionService.compressDataAsync(data)
                .thenApply(compressedData -> {
                    logger.info("Compressed data with ID: {}", data.id());
                    return ResponseEntity.ok(compressedData);
                });
        }

        /**
         * Retrieves data by ID from the cache or data service.
         * @param id The ID of the data.
         * @return A ResponseEntity containing the data.
         */
        @Cacheable(value = "data", key = "#id")
        @GetMapping("/{id}")
        public ResponseEntity<Data> getDataById(@PathVariable @NotBlank String id) {
            requestCounter.increment();
            return requestTimer.record(() -> {
                logger.info("Fetching data with ID: {}", id);
                Data data = dataService.findById(id);
                return ResponseEntity.ok(data);
            });
        }
    }

    @RestController
    @RequestMapping("/compute")
    @Validated
    public class ComputationController {
        private final TuringMachineSimulator turingMachineSimulator;

        public ComputationController(TuringMachineSimulator turingMachineSimulator) {
            this.turingMachineSimulator = turingMachineSimulator;
        }

        /**
         * Executes a computation based on the provided request.
         * @param request The computation request.
         * @return A ResponseEntity containing the computation result.
         */
        @PostMapping("/execute")
        public ResponseEntity<ComputationResult> executeComputation(@Valid @RequestBody ComputationRequest request) {
            logger.info("Executing computation for request: {}", request.data());
            ComputationResult result = turingMachineSimulator.simulate(request);
            return ResponseEntity.ok(result);
        }
    }

    @RestController
    @RequestMapping("/health")
    public class HealthCheckController {
        /**
         * Checks the health status of the service.
         * @return A ResponseEntity with the health status.
         */
        @GetMapping("/status")
        public ResponseEntity<String> checkHealth() {
            logger.info("Health check requested");
            return ResponseEntity.ok("Service is running");
        }
    }

    // Exception Handling
    @RestControllerAdvice
    public class GlobalExceptionHandler {
        private static final Logger logger = LoggerFactory.getLogger(GlobalExceptionHandler.class);

        @ExceptionHandler(Exception.class)
        public ResponseEntity<ErrorResponse> handleException(Exception e) {
            logger.error("Unexpected error occurred", e);
            ErrorResponse error = new ErrorResponse(
                HttpStatus.INTERNAL_SERVER_ERROR.value(),
                "An unexpected error occurred",
                e.getMessage(),
                Instant.now().toString()
            );
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).body(error);
        }

        @ExceptionHandler(InvalidComputationRequestException.class)
        public ResponseEntity<ErrorResponse> handleInvalidComputationRequestException(
                InvalidComputationRequestException e) {
            logger.warn("Invalid computation request", e);
            ErrorResponse error = new ErrorResponse(
                HttpStatus.BAD_REQUEST.value(),
                "Invalid computation request",
                e.getMessage(),
                Instant.now().toString()
            );
            return ResponseEntity.status(HttpStatus.BAD_REQUEST).body(error);
        }

        @ExceptionHandler(MethodArgumentNotValidException.class)
        public ResponseEntity<ErrorResponse> handleValidationException(MethodArgumentNotValidException e) {
            String message = e.getBindingResult().getFieldErrors().stream()
                .map(error -> error.getField() + ": " + error.getDefaultMessage())
                .collect(Collectors.joining(", "));
            logger.warn("Validation failed: {}", message);
            ErrorResponse error = new ErrorResponse(
                HttpStatus.BAD_REQUEST.value(),
                "Validation failed",
                message,
                Instant.now().toString()
            );
            return ResponseEntity.status(HttpStatus.BAD_REQUEST).body(error);
        }
    }
}