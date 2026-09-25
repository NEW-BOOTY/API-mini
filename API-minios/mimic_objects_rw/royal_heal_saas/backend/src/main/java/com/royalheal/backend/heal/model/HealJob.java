package com.royalheal.backend.heal.model;
import java.time.Instant;
public class HealJob {
    public enum Status { REQUESTED, IN_PROGRESS, COMPLETED, FAILED }
    private String jobId; private String plan; private Status status; private String owner;
    private Instant createdAt = Instant.now(); private Instant updatedAt = Instant.now();

    public HealJob(String jobId, String plan, Status status, String owner, Instant createdAt, Instant updatedAt) {
        this.jobId=jobId; this.plan=plan; this.status=status; this.owner=owner; this.createdAt=createdAt; this.updatedAt=updatedAt;
    }
    public String getJobId(){return jobId;} public String getPlan(){return plan;}
    public Status getStatus(){return status;} public void setStatus(Status s){this.status=s; this.updatedAt=Instant.now();}
    public String getOwner(){return owner;} public Instant getCreatedAt(){return createdAt;} public Instant getUpdatedAt(){return updatedAt;}
}
