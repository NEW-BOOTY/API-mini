package com.devinroyal.phc.core;
import java.math.BigInteger;
public final class PrimeOperator {
    public static SpectralPrime add(SpectralPrime a, SpectralPrime b) {
        BigInteger sum = a.getPrimeValue().add(b.getPrimeValue());
        return new SpectralPrime(nextPrime(sum));
    }
    public static SpectralPrime multiply(SpectralPrime a, SpectralPrime b) {
        BigInteger prod = a.getPrimeValue().multiply(b.getPrimeValue());
        return new SpectralPrime(nextPrime(prod));
    }
    private static BigInteger nextPrime(BigInteger n) {
        while (!n.isProbablePrime(100)) n = n.add(BigInteger.ONE);
        return n;
    }
    private PrimeOperator() {}
}
