package com.devinroyal.phc.lambda;
import java.util.*;
import com.devinroyal.phc.core.SpectralPrime;
import com.devinroyal.phc.util.ComplexUtils;
public final class LambdaNumber {
    private final Map<List<Integer>, Double> terms;
    public LambdaNumber() { this.terms = new HashMap<>(); }
    public LambdaNumber(double scalar) { this(); if (scalar != 0) terms.put(List.of(), scalar); }
    public LambdaNumber(int prime, double coeff) { this(); if (coeff != 0 && isPrime(prime)) terms.put(List.of(prime), coeff); }
    public LambdaNumber add(LambdaNumber other) {
        LambdaNumber res = new LambdaNumber();
        res.terms.putAll(this.terms);
        other.terms.forEach((k,v) -> res.terms.merge(k, v, Double::sum));
        return res;
    }
    public LambdaNumber multiply(LambdaNumber other) {
        LambdaNumber res = new LambdaNumber();
        for (var e1 : this.terms.entrySet())
            for (var e2 : other.terms.entrySet()) {
                List<Integer> merged = mergeMonomials(e1.getKey(), e2.getKey());
                double coeff = e1.getValue() * e2.getValue();
                res.terms.merge(merged, coeff, Double::sum);
            }
        return res;
    }
    private List<Integer> mergeMonomials(List<Integer> a, List<Integer> b) {
        List<Integer> merged = new ArrayList<>(a);
        merged.addAll(b);
        merged.sort(Integer::compareTo);
        List<Integer> reduced = new ArrayList<>();
        int count = 1;
        for (int i = 1; i <= merged.size(); i++) {
            if (i < merged.size() && merged.get(i).equals(merged.get(i-1))) count++;
            else {
                int p = merged.get(i-1);
                count %= p;
                for (int k = 0; k < count; k++) reduced.add(p);
                count = 1;
            }
        }
        return reduced;
    }
    public double norm() { return Math.sqrt(terms.values().stream().mapToDouble(v->v*v).sum()); }
    public ComplexUtils.Complex toComplexApprox() {
        double re=0, im=0;
        for (var e : terms.entrySet()) {
            double phase = e.getKey().stream().mapToInt(p->p).mapToDouble(p->2*Math.PI/p).sum();
            re += e.getValue() * Math.cos(phase);
            im += e.getValue() * Math.sin(phase);
        }
        return new ComplexUtils.Complex(re, im);
    }
    public static LambdaNumber fromSpectralPrime(SpectralPrime sp) {
        return new LambdaNumber(sp.getPrimeValue().intValue(), sp.getAmplitude());
    }
    public String toString() { return terms.toString(); }
    private static boolean isPrime(int n) { if (n<2) return false; for (int i=2; i*i<=n; i++) if (n%i==0) return false; return true; }
}
