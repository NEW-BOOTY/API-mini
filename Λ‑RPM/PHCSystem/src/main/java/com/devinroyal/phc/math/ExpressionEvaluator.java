/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.math;

import com.devinroyal.phc.primes.PrimeToolkit;
import com.devinroyal.phc.riemann.RiemannZeta;
import java.util.Locale;

public final class ExpressionEvaluator {
    public double evaluate(final String expression) {
        if (expression == null || expression.trim().isEmpty()) {
            throw new IllegalArgumentException("Expression cannot be empty.");
        }
        final Parser parser = new Parser(expression);
        final double value = parser.parseExpression();
        parser.skipWhitespace();
        if (!parser.isAtEnd()) {
            throw new IllegalArgumentException("Unexpected token at position " + parser.position + ": " + parser.peek());
        }
        if (!Double.isFinite(value)) {
            throw new ArithmeticException("Expression produced a non-finite result.");
        }
        return value;
    }

    private static final class Parser {
        private final String input;
        private int position;

        private Parser(final String input) {
            this.input = input;
        }

        private double parseExpression() {
            double value = parseTerm();
            while (true) {
                skipWhitespace();
                if (match('+')) value += parseTerm();
                else if (match('-')) value -= parseTerm();
                else return value;
            }
        }

        private double parseTerm() {
            double value = parsePower();
            while (true) {
                skipWhitespace();
                if (match('*')) value *= parsePower();
                else if (match('/')) {
                    final double divisor = parsePower();
                    if (divisor == 0.0) throw new ArithmeticException("Division by zero.");
                    value /= divisor;
                } else return value;
            }
        }

        private double parsePower() {
            double value = parseUnary();
            skipWhitespace();
            if (match('^')) value = Math.pow(value, parsePower());
            return value;
        }

        private double parseUnary() {
            skipWhitespace();
            if (match('+')) return parseUnary();
            if (match('-')) return -parseUnary();
            return parsePrimary();
        }

        private double parsePrimary() {
            skipWhitespace();
            if (match('(')) {
                final double value = parseExpression();
                expect(')');
                return value;
            }
            if (isLetter(peek())) {
                final String identifier = parseIdentifier().toLowerCase(Locale.ROOT);
                if ("pi".equals(identifier)) return Math.PI;
                if ("e".equals(identifier)) return Math.E;
                expect('(');
                final double arg = parseExpression();
                expect(')');
                return applyFunction(identifier, arg);
            }
            return parseNumber();
        }

        private double applyFunction(final String name, final double arg) {
            switch (name) {
                case "sin": return Math.sin(arg);
                case "cos": return Math.cos(arg);
                case "tan": return Math.tan(arg);
                case "sqrt":
                    if (arg < 0.0) throw new ArithmeticException("sqrt argument must be non-negative.");
                    return Math.sqrt(arg);
                case "log":
                    if (arg <= 0.0) throw new ArithmeticException("log argument must be positive.");
                    return Math.log(arg);
                case "abs": return Math.abs(arg);
                case "prime": return PrimeToolkit.isPrime(Math.round(arg)) ? 1.0 : 0.0;
                case "pi_count": return PrimeToolkit.primeCount(checkedInt(arg, "pi_count"));
                case "nthprime": return PrimeToolkit.nthPrime(checkedInt(arg, "nthprime"));
                case "zeta": return RiemannZeta.zetaReal(arg, 20_000);
                default: throw new IllegalArgumentException("Unknown function: " + name);
            }
        }

        private int checkedInt(final double value, final String function) {
            if (value < 0 || value > Integer.MAX_VALUE || Math.rint(value) != value) {
                throw new IllegalArgumentException(function + " expects a non-negative integer argument.");
            }
            return (int) value;
        }

        private double parseNumber() {
            skipWhitespace();
            final int start = position;
            while (!isAtEnd() && (Character.isDigit(peek()) || peek() == '.')) position++;
            if (!isAtEnd() && (peek() == 'e' || peek() == 'E')) {
                position++;
                if (!isAtEnd() && (peek() == '+' || peek() == '-')) position++;
                while (!isAtEnd() && Character.isDigit(peek())) position++;
            }
            if (start == position) throw new IllegalArgumentException("Expected number at position " + position + ".");
            return Double.parseDouble(input.substring(start, position));
        }

        private String parseIdentifier() {
            final int start = position;
            while (!isAtEnd() && (isLetter(peek()) || Character.isDigit(peek()) || peek() == '_')) position++;
            return input.substring(start, position);
        }

        private void expect(final char expected) {
            skipWhitespace();
            if (!match(expected)) throw new IllegalArgumentException("Expected '" + expected + "' at position " + position + ".");
        }

        private boolean match(final char c) {
            if (!isAtEnd() && input.charAt(position) == c) {
                position++;
                return true;
            }
            return false;
        }

        private char peek() { return isAtEnd() ? '\0' : input.charAt(position); }
        private boolean isAtEnd() { return position >= input.length(); }
        private void skipWhitespace() { while (!isAtEnd() && Character.isWhitespace(peek())) position++; }
        private boolean isLetter(final char c) { return Character.isLetter(c); }
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
