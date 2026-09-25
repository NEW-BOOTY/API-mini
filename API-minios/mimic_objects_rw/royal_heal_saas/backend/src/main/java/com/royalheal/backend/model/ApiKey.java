package com.royalheal.backend.model;
public class ApiKey {
    private String id; private String hashedKey; private String owner; private boolean active;
    public ApiKey(String id, String hashedKey, String owner, boolean active) {
        this.id=id; this.hashedKey=hashedKey; this.owner=owner; this.active=active;
    }
    public String getId(){return id;} public String getHashedKey(){return hashedKey;}
    public String getOwner(){return owner;} public boolean isActive(){return active;}
}
