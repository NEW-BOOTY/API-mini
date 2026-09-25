import java.util.ArrayList;
import java.util.List;

/** Copyright © 2024 Devin B. Royal. All Rights Reserved. */
public class QuantumProcessControlBlock {
    private int processId;
    private int qubitsRequired;
    private String state;
    private QuantumState quantumState;
    private List<String> executionLog;

    public QuantumProcessControlBlock(int processId, int qubitsRequired) {
        this.processId = processId;
        this.qubitsRequired = qubitsRequired;
        this.state = "ready";
        this.quantumState = new QuantumState(qubitsRequired);
        this.executionLog = new ArrayList<>();
    }

    public int getProcessId() {
        return processId;
    }

    public int getQubitsRequired() {
        return qubitsRequired;
    }

    public String getState() {
        return state;
    }

    public void setState(String state) {
        this.state = state;
        logStateChange(state);
    }

    public QuantumState getQuantumState() {
        return quantumState;
    }

    public void setQuantumState(QuantumState quantumState) {
        this.quantumState = quantumState;
    }

    private void logStateChange(String newState) {
        executionLog.add("State changed to: " + newState);
    }

    public List<String> getExecutionLog() {
        return executionLog;
    }
}

/** Copyright © 2024 Devin B. Royal. All Rights Reserved. */
