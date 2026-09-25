package com.devinroyal.phc.util;
import java.util.Objects;
public final class ComplexUtils {
    public static class Complex {
        public final double re, im;
        public Complex(double re, double im) { this.re = re; this.im = im; }
        public Complex add(Complex o) { return new Complex(re + o.re, im + o.im); }
        public Complex multiply(Complex o) { return new Complex(re*o.re - im*o.im, re*o.im + im*o.re); }
        public double abs() { return Math.hypot(re, im); }
        public String toString() { return String.format("(%.4f+%.4fi)", re, im); }
    }
    private ComplexUtils() {}
}
