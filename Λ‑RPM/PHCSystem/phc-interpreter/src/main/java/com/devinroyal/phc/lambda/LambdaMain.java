package com.devinroyal.phc.lambda;
import com.devinroyal.phc.util.Logger;
public final class LambdaMain {
    public static void main(String[] args) {
        Logger.info("Λ‑RPM Demonstration");
        LambdaNumber a = new LambdaNumber(2, 1.0);
        LambdaNumber b = new LambdaNumber(3, 1.0);
        LambdaNumber ab = a.multiply(b);
        LambdaNumber ba = b.multiply(a);
        Logger.info("a·b = " + ab);
        Logger.info("b·a = " + ba);
        Logger.info("Non‑commutativity norm = " + ab.add(ba.negate()).norm());
        Logger.info("a·b complex approx = " + ab.toComplexApprox());
    }
}
