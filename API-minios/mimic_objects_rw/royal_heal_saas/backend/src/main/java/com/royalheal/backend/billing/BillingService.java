package com.royalheal.backend.billing;
import com.stripe.model.Event;
import com.stripe.model.Subscription;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import java.util.Optional;
@Service
public class BillingService {
    private static final Logger log = LoggerFactory.getLogger(BillingService.class);
    public void processEvent(Event event) {
        extractSubscription(event).ifPresent(sub ->
            log.info("Subscription {} for {} is {}", sub.getId(), sub.getCustomer(), sub.getStatus())
        );
    }
    private Optional<Subscription> extractSubscription(Event event) {
        return Optional.ofNullable(event.getDataObjectDeserializer()
            .getObject()
            .filter(Subscription.class::isInstance)
            .map(Subscription.class::cast)
            .orElse(null));
    }
}
