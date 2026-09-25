package com.royalheal.agent;
import com.royalheal.agent.cli.HealCommand;
import picocli.CommandLine;
@CommandLine.Command(name="royal-agent", subcommands={HealCommand.class})
public class RoyalAgent {
    public static void main(String[] args) {
        System.exit(new CommandLine(new RoyalAgent()).execute(args));
    }
}
