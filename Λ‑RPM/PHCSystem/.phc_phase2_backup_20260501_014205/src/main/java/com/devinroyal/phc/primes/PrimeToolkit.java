/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.primes;

import java.math.BigInteger;
import java.util.ArrayList;
import java.util.BitSet;
import java.util.Collections;
import java.util.List;

public final class PrimeToolkit {
    private PrimeToolkit() {}

    public static boolean isPrime(final long value) {
        if (value < 2) return false;
        if (value == 2 || value == 3) return true;
        if ((value & 1L) == 0 || value % 3 == 0) return false;
        if (value < 4_759_123_141L) {
            for (long i = 5; i * i <= value; i += 6) {
                if (value % i == 0 || value % (i + 2) == 0) return false;
            }
            return true;
        }
        return BigInteger.valueOf(value).isProbablePrime(40);
    }

    public static List<Integer> sieve(final int limit) {
        if (limit < 2) return Collections.emptyList();
        final BitSet composite = new BitSet(limit + 1);
        final List<Integer> primes = new ArrayList<>();
        for (int p = 2; p <= limit; p++) {
            if (!composite.get(p)) {
                primes.add(p);
                if ((long) p * p <= limit) {
                    for (long q = (long) p * p; q <= limit; q += p) {
                        composite.set((int) q);
                    }
                }
            }
        }
        return primes;
    }

    public static int primeCount(final int limit) {
        return sieve(limit).size();
    }

    public static long nthPrime(final int n) {
        if (n <= 0) throw new IllegalArgumentException("n must be positive.");
        if (n == 1) return 2L;
        int estimate = n < 6 ? 15 : (int) Math.ceil(n * (Math.log(n) + Math.log(Math.log(n)))) + 8;
        while (true) {
            final List<Integer> primes = sieve(estimate);
            if (primes.size() >= n) return primes.get(n - 1);
            estimate *= 2;
        }
    }

    public static long nextPrime(final long value) {
        if (value <= 2) return 2L;
        long candidate = (value % 2 == 0) ? value + 1 : value;
        while (!isPrime(candidate)) {
            if (candidate > Long.MAX_VALUE - 2) throw new ArithmeticException("Prime search overflow.");
            candidate += 2;
        }
        return candidate;
    }

    public static double vonMangoldt(final long n) {
        if (n < 2) return 0.0;
        for (long p = 2; p * p <= n; p = nextPrime(p + 1)) {
            long power = p;
            while (power < n && power <= Long.MAX_VALUE / p) power *= p;
            if (power == n) return Math.log(p);
        }
        return isPrime(n) ? Math.log(n) : 0.0;
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
