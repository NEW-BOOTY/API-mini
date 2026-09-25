/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.math;

import java.util.Locale;
import java.util.Objects;

public final class Complex {
    public static final Complex ZERO = new Complex(0.0, 0.0);
    public static final Complex ONE = new Complex(1.0, 0.0);
    public static final Complex I = new Complex(0.0, 1.0);

    private final double real;
    private final double imaginary;

    public Complex(final double real, final double imaginary) {
        if (!Double.isFinite(real) || !Double.isFinite(imaginary)) {
            throw new IllegalArgumentException("Complex components must be finite numbers.");
        }
        this.real = real;
        this.imaginary = imaginary;
    }

    public double real() { return real; }
    public double imaginary() { return imaginary; }

    public Complex add(final Complex other) {
        Objects.requireNonNull(other, "other");
        return new Complex(real + other.real, imaginary + other.imaginary);
    }

    public Complex subtract(final Complex other) {
        Objects.requireNonNull(other, "other");
        return new Complex(real - other.real, imaginary - other.imaginary);
    }

    public Complex multiply(final Complex other) {
        Objects.requireNonNull(other, "other");
        return new Complex(real * other.real - imaginary * other.imaginary,
                real * other.imaginary + imaginary * other.real);
    }

    public Complex divide(final Complex other) {
        Objects.requireNonNull(other, "other");
        final double denominator = other.real * other.real + other.imaginary * other.imaginary;
        if (denominator == 0.0) {
            throw new ArithmeticException("Complex division by zero.");
        }
        return new Complex((real * other.real + imaginary * other.imaginary) / denominator,
                (imaginary * other.real - real * other.imaginary) / denominator);
    }

    public Complex scale(final double scalar) {
        if (!Double.isFinite(scalar)) {
            throw new IllegalArgumentException("Scalar must be finite.");
        }
        return new Complex(real * scalar, imaginary * scalar);
    }

    public Complex negate() { return new Complex(-real, -imaginary); }
    public double abs() { return Math.hypot(real, imaginary); }
    public double absSquared() { return real * real + imaginary * imaginary; }
    public Complex conjugate() { return new Complex(real, -imaginary); }

    public Complex exp() {
        final double er = Math.exp(real);
        return new Complex(er * Math.cos(imaginary), er * Math.sin(imaginary));
    }

    public Complex log() {
        return new Complex(Math.log(abs()), Math.atan2(imaginary, real));
    }

    public Complex pow(final Complex exponent) {
        Objects.requireNonNull(exponent, "exponent");
        if (abs() == 0.0) {
            if (exponent.real == 0.0 && exponent.imaginary == 0.0) {
                return ONE;
            }
            return ZERO;
        }
        return log().multiply(exponent).exp();
    }

    public static Complex fromPolar(final double radius, final double theta) {
        if (!Double.isFinite(radius) || !Double.isFinite(theta)) {
            throw new IllegalArgumentException("Polar components must be finite.");
        }
        return new Complex(radius * Math.cos(theta), radius * Math.sin(theta));
    }

    @Override
    public String toString() {
        return String.format(Locale.ROOT, "%.12f%+.12fi", real, imaginary);
    }

    @Override
    public boolean equals(final Object obj) {
        if (this == obj) return true;
        if (!(obj instanceof Complex)) return false;
        final Complex other = (Complex) obj;
        return Double.compare(real, other.real) == 0 && Double.compare(imaginary, other.imaginary) == 0;
    }

    @Override
    public int hashCode() {
        return Objects.hash(real, imaginary);
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
