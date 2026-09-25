package com.royalheal.agent.cli;
import com.royalheal.agent.comm.ApiClient;
import picocli.CommandLine.Command;
import picocli.CommandLine.Option;
import java.util.Map;
import java.util.concurrent.Callable;
@Command(name="heal")
public class HealCommand implements Callable<Integer> {
    @Option(names={"-k","--api-key"}, required=true) private String apiKey;
    @Option(names={"-e","--endpoint"}, defaultValue="https://localhost:8080") private String endpoint;
    @Option(names={"-m","--metadata"}) private String metadata;
    @Override
    public Integer call() throws Exception {
        ApiClient client = new ApiClient(endpoint, apiKey);
        System.out.println("Requesting heal...");
        Map<String,Object> plan = client.requestHeal(metadata!=null?metadata:"{}");
        System.out.println("Healing plan received: " + plan.get("plan"));
        client.streamLogs(plan.get("jobId").toString(), "Healing completed.");
        return 0;
    }
}
