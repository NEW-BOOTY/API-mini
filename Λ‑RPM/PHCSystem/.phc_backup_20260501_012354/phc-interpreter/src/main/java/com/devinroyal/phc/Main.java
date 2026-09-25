package com.devinroyal.phc;
import com.devinroyal.phc.engine.PHCInterpreter;
import com.devinroyal.phc.util.Logger;
import java.util.Scanner;
public final class Main {
    public static void main(String[] args) {
        Logger.info("PHC Interpreter (Λ‑RPM ready)");
        PHCInterpreter interpreter = new PHCInterpreter();
        try (Scanner sc = new Scanner(System.in)) {
            System.out.print("PHC> ");
            while (sc.hasNextLine()) {
                String line = sc.nextLine().trim();
                if (line.equals("exit")) break;
                double result = interpreter.evaluate(line);
                System.out.println("= " + result);
                System.out.print("PHC> ");
            }
        }
    }
}
