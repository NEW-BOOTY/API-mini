package com.devinroyal.phc.engine;
public final class ExpressionNode {
    private final char op;
    private final double val;
    private final ExpressionNode left, right;
    public ExpressionNode(double v) { op = 0; val = v; left = right = null; }
    public ExpressionNode(char op, ExpressionNode l, ExpressionNode r) { this.op = op; this.val = 0; this.left = l; this.right = r; }
    public double eval() {
        if (op == 0) return val;
        double lv = left.eval(), rv = right.eval();
        switch (op) {
            case '+': return lv + rv;
            case '-': return lv - rv;
            case '*': return lv * rv;
            case '/': return lv / rv;
            default: throw new UnsupportedOperationException();
        }
    }
}
