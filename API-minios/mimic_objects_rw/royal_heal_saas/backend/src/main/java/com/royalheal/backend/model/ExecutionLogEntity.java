package com.royalheal.backend.model;
import jakarta.persistence.*;
import java.time.Instant;
@Entity @Table(name="execution_logs")
public class ExecutionLogEntity {
    @Id @GeneratedValue(strategy=GenerationType.UUID) private String id;
    private String jobId; private String logLine; private Instant timestamp = Instant.now();
    public String getId(){return id;} public void setId(String id){this.id=id;}
    public String getJobId(){return jobId;} public void setJobId(String jid){this.jobId=jid;}
    public String getLogLine(){return logLine;} public void setLogLine(String ll){this.logLine=ll;}
    public Instant getTimestamp(){return timestamp;} public void setTimestamp(Instant ts){this.timestamp=ts;}
}
