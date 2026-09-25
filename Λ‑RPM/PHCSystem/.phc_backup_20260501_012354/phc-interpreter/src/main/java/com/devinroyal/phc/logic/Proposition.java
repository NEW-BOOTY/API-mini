package com.devinroyal.phc.logic;
public final class Proposition {
    private final String expr;
    public Proposition(String expr) { this.expr = expr; }
    public boolean evaluate() { return expr.contains("true"); }
}
