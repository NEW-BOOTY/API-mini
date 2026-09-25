package com.devinroyal.phc.core;
import java.util.*;
public final class PhiLattice {
    private final List<double[]> layers;
    public PhiLattice(int dim, int modulus) {
        layers = new ArrayList<>();
        for (int i=0; i<dim; i++) layers.add(new double[dim]);
    }
    public double[] getLayer(int i) { return layers.get(i); }
}
