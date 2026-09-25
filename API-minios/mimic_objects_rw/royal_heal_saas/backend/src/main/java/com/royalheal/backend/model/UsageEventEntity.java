package com.royalheal.backend.model;
import jakarta.persistence.*;
import java.time.Instant;
@Entity @Table(name="usage_events")
public class UsageEventEntity {
    @Id @GeneratedValue(strategy=GenerationType.UUID) private String id;
    private String apiKeyId; private String jobId; private String eventType;
    private Instant createdAt = Instant.now();
    public String getId(){return id;} public void setId(String id){this.id=id;}
    public String getApiKeyId(){return apiKeyId;} public void setApiKeyId(String ak){this.apiKeyId=ak;}
    public String getJobId(){return jobId;} public void setJobId(String jid){this.jobId=jid;}
    public String getEventType(){return eventType;} public void setEventType(String et){this.eventType=et;}
    public Instant getCreatedAt(){return createdAt;} public void setCreatedAt(Instant ca){this.createdAt=ca;}
}
