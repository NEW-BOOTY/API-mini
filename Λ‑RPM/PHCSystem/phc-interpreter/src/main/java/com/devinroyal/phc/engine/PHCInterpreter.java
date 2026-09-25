package com.devinroyal.phc.engine;
import com.devinroyal.phc.core.PrimeField;
import com.devinroyal.phc.util.Logger;
public final class PHCInterpreter {
    private final PrimeField field;
    public PHCInterpreter() { this.field = new PrimeField(100); }
    public double evaluate(String expression) {
        SymbolicParser parser = new SymbolicParser();
        ExpressionNode node = parser.parse(expression);
        double result = node.eval();
        Logger.info("Evaluated: " + expression + " = " + result);
        return result;
    }
    public PrimeField getField() { return field; }
}
