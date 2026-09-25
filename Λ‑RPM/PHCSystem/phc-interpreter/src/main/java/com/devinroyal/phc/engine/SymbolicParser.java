package com.devinroyal.phc.engine;
import java.util.*;
public final class SymbolicParser {
    public ExpressionNode parse(String expr) { return new ExpressionNode(Double.parseDouble(expr)); }
}
