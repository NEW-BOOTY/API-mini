/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.core;

import com.devinroyal.phc.primes.PrimeToolkit;
import java.util.Locale;

public final class SpectralPrime {
    private final long prime;
    private final double logFrequency;
    private final double harmonicAmplitude;
    private final double phase;

    public SpectralPrime(final long prime) {
        if (!PrimeToolkit.isPrime(prime)) {
            throw new IllegalArgumentException("Value is not prime: " + prime);
        }
        this.prime = prime;
        this.logFrequency = Math.log(prime);
        this.harmonicAmplitude = 1.0 / Math.sqrt(prime);
        this.phase = (prime % 360L) * Math.PI / 180.0;
    }

    public long prime() { return prime; }
    public double logFrequency() { return logFrequency; }
    public double harmonicAmplitude() { return harmonicAmplitude; }
    public double phase() { return phase; }

    public double sample(final double t) {
        if (!Double.isFinite(t)) throw new IllegalArgumentException("t must be finite.");
        return harmonicAmplitude * Math.cos(logFrequency * t + phase);
    }

    @Override
    public String toString() {
        return String.format(Locale.ROOT, "SpectralPrime{p=%d, logFrequency=%.12f, amplitude=%.12f, phase=%.12f}",
                prime, logFrequency, harmonicAmplitude, phase);
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
