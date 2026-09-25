package com.devinroyal.phc.core;
import java.math.BigInteger;
import java.util.*;
import com.devinroyal.phc.util.Logger;
public final class PrimeField {
    private final Set<SpectralPrime> elements;
    public PrimeField(int upTo) {
        elements = new HashSet<>();
        for (int n = 2; n <= upTo; n++) if (BigInteger.valueOf(n).isProbablePrime(100))
            elements.add(new SpectralPrime(BigInteger.valueOf(n)));
        Logger.info("PrimeField built with " + elements.size() + " primes");
    }
    public boolean contains(SpectralPrime sp) { return elements.contains(sp); }
    public Set<SpectralPrime> getElements() { return Collections.unmodifiableSet(elements); }
}
