package com.royalheal.backend.model;
import jakarta.persistence.*;
import java.time.Instant;
@Entity @Table(name="heal_jobs")
public class HealJobEntity {
    @Id @GeneratedValue(strategy=GenerationType.UUID) private String jobId;
    private String owner; private String plan; private String status;
    private Instant createdAt = Instant.now(); private Instant updatedAt = Instant.now();
    // getters & setters
    public String getJobId(){return jobId;} public void setJobId(String id){this.jobId=id;}
    public String getOwner(){return owner;} public void setOwner(String o){this.owner=o;}
    public String getPlan(){return plan;} public void setPlan(String p){this.plan=p;}
    public String getStatus(){return status;} public void setStatus(String s){this.status=s;}
    public Instant getCreatedAt(){return createdAt;} public void setCreatedAt(Instant ca){this.createdAt=ca;}
    public Instant getUpdatedAt(){return updatedAt;} public void setUpdatedAt(Instant ua){this.updatedAt=ua;}
}
