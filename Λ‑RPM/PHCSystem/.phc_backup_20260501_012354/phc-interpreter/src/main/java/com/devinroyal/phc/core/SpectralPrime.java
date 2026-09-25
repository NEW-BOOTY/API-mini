package com.devinroyal.phc.core;
import java.math.BigInteger;
import java.util.UUID;
import com.devinroyal.phc.util.Logger;
public final class SpectralPrime {
    private final BigInteger prime;
    private final double freq, amplitude;
    private final UUID id;
    public SpectralPrime(BigInteger prime) {
        if (prime == null || !prime.isProbablePrime(100)) throw new IllegalArgumentException("Not prime: " + prime);
        this.prime = prime;
        this.freq = Math.log(prime.doubleValue()) / Math.log(2);
        this.amplitude = 1.0 / Math.sqrt(prime.doubleValue());
        this.id = UUID.randomUUID();
        Logger.info("SpectralPrime created for " + prime);
    }
    public BigInteger getPrimeValue() { return prime; }
    public double getFrequency() { return freq; }
    public double getAmplitude() { return amplitude; }
    public String toString() { return "π_" + prime + " (ƒ=" + freq + ", A=" + amplitude + ")"; }
}
