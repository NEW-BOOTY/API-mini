package com.royalheal.backend.model;
import jakarta.persistence.*;
import java.time.Instant;
@Entity @Table(name="api_keys")
public class ApiKeyEntity {
    @Id @GeneratedValue(strategy=GenerationType.UUID) private String id;
    private String hashedKey; private String owner; private boolean active = true;
    private Instant createdAt = Instant.now(); private Instant updatedAt = Instant.now();
    // getters & setters
    public String getId(){return id;} public void setId(String id){this.id=id;}
    public String getHashedKey(){return hashedKey;} public void setHashedKey(String hk){this.hashedKey=hk;}
    public String getOwner(){return owner;} public void setOwner(String o){this.owner=o;}
    public boolean isActive(){return active;} public void setActive(boolean a){this.active=a;}
    public Instant getCreatedAt(){return createdAt;} public void setCreatedAt(Instant ca){this.createdAt=ca;}
    public Instant getUpdatedAt(){return updatedAt;} public void setUpdatedAt(Instant ua){this.updatedAt=ua;}
}
