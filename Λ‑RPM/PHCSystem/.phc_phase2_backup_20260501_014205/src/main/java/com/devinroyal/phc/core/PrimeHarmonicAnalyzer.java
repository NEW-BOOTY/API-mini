/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.core;

import com.devinroyal.phc.primes.PrimeToolkit;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

public final class PrimeHarmonicAnalyzer {
    public HarmonicReport analyze(final int limit, final double t) {
        if (limit < 2) throw new IllegalArgumentException("limit must be >= 2.");
        if (!Double.isFinite(t)) throw new IllegalArgumentException("t must be finite.");
        final List<Integer> primes = PrimeToolkit.sieve(limit);
        double signal = 0.0;
        double energy = 0.0;
        final List<SpectralPrime> spectrum = new ArrayList<>();
        for (final int p : primes) {
            final SpectralPrime sp = new SpectralPrime(p);
            spectrum.add(sp);
            final double sample = sp.sample(t);
            signal += sample;
            energy += sample * sample;
        }
        return new HarmonicReport(limit, t, primes.size(), signal, energy, spectrum);
    }

    public static final class HarmonicReport {
        public final int limit;
        public final double t;
        public final int primeCount;
        public final double signal;
        public final double energy;
        public final List<SpectralPrime> spectrum;

        private HarmonicReport(final int limit, final double t, final int primeCount, final double signal,
                               final double energy, final List<SpectralPrime> spectrum) {
            this.limit = limit;
            this.t = t;
            this.primeCount = primeCount;
            this.signal = signal;
            this.energy = energy;
            this.spectrum = List.copyOf(spectrum);
        }

        public String toJson() {
            return String.format(Locale.ROOT,
                    "{\"limit\":%d,\"t\":%.12f,\"primeCount\":%d,\"signal\":%.12f,\"energy\":%.12f}",
                    limit, t, primeCount, signal, energy);
        }
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
