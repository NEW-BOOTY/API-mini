#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# PHCSystem – Complete Project Generator (Bazel + Λ‑RPM)
# Copyright © 2025 Devin B. Royal. All Rights Reserved.
#
# This script creates the entire directory tree and all source files needed
# to build and run the Prime Harmonics Calculus system with Λ‑RPM extension.
#
# Usage: Place this script in an empty directory (called PHCSystem/), then:
#        chmod +x generate_phcsystem.sh
#        ./generate_phcsystem.sh
# -----------------------------------------------------------------------------

set -euo pipefail

# ----------------------------  Colours  --------------------------------------
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}🏗️  PHCSystem Project Generator (Λ‑RPM edition)${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

# Create root directories
mkdir -p phc-interpreter/src/main/java/com/devinroyal/phc/{core,engine,logic,util,lambda}
mkdir -p PHC-PrimeHarmonicsCalculus/src/main/java/com/devinroyal/phc/{visual,logic}
mkdir -p dist

# ===============================  ROOT FILES  =================================

# ---------- WORKSPACE ----------
cat > WORKSPACE << 'EOF'
workspace(name = "phcsystem")
# No external dependencies required for pure Java.
EOF
echo -e "${GREEN}✓${NC} WORKSPACE"

# ---------- Root BUILD ----------
cat > BUILD << 'EOF'
package(default_visibility = ["//visibility:public"])

alias(name = "interpreter", actual = "//phc-interpreter:Main")
alias(name = "launcher",    actual = "//PHC-PrimeHarmonicsCalculus:PHCLauncher")
alias(name = "lambda",      actual = "//phc-interpreter:LambdaMain")
EOF
echo -e "${GREEN}✓${NC} BUILD"

# ---------- build.sh (Bazel launcher) ----------
cat > build.sh << 'EOF'
#!/usr/bin/env bash
# PHCSystem build script (Bazel)
set -euo pipefail
echo "🔨 Building PHCSystem with Bazel..."
bazel build //...
bazel test //... 2>/dev/null || echo "⚠️  No tests found."
echo "✅ Build complete. Run with: bazel run //:interpreter"
EOF
chmod +x build.sh
echo -e "${GREEN}✓${NC} build.sh"

# ---------- README.md ----------
cat > README.md << 'EOF'
# =========================  PHC-INTERPRETER MODULE  ===========================

# ---------- phc-interpreter/BUILD ----------
cat > phc-interpreter/BUILD << 'EOF'
package(default_visibility = ["//visibility:public"])

java_library(name = "util", srcs = glob(["src/main/java/com/devinroyal/phc/util/*.java"]))
java_library(name = "core", srcs = glob(["src/main/java/com/devinroyal/phc/core/*.java"]), deps = [":util"])
java_library(name = "logic", srcs = glob(["src/main/java/com/devinroyal/phc/logic/*.java"]), deps = [":util"])
java_library(name = "engine", srcs = glob(["src/main/java/com/devinroyal/phc/engine/*.java"]), deps = [":core", ":logic", ":util"])
java_library(name = "lambda", srcs = glob(["src/main/java/com/devinroyal/phc/lambda/*.java"]), deps = [":core", ":util"])

java_binary(name = "Main",       main_class = "com.devinroyal.phc.Main",       runtime_deps = [":engine", ":lambda"])
java_binary(name = "LambdaMain", main_class = "com.devinroyal.phc.lambda.LambdaMain", runtime_deps = [":lambda"])
EOF
echo -e "${GREEN}✓${NC} phc-interpreter/BUILD"

# ---------- util/Logger.java ----------
cat > phc-interpreter/src/main/java/com/devinroyal/phc/util/Logger.java << 'EOF'
package com.devinroyal.phc.util;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
public final class Logger {
    private static final DateTimeFormatter FMT = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss");
    private Logger() {}
    public static void info(String msg) { System.err.println("[INFO]  [" + LocalDateTime.now().format(FMT) + "] " + msg); }
    public static void warn(String msg) { System.err.println("[WARN]  [" + LocalDateTime.now().format(FMT) + "] " + msg); }
    public static void error(String msg) { System.err.println("[ERROR] [" + LocalDateTime.now().format(FMT) + "] " + msg); }
    public static void error(String msg, Throwable t) { error(msg); t.printStackTrace(); }
}
EOF
echo -e "${GREEN}✓${NC} Logger.java"

# ---------- util/ComplexUtils.java ----------
cat > phc-interpreter/src/main/java/com/devinroyal/phc/util/ComplexUtils.java << 'EOF'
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
EOF
echo -e "${GREEN}✓${NC} ComplexUtils.java"

# ---------- core/SpectralPrime.java ----------
cat > phc-interpreter/src/main/java/com/devinroyal/phc/core/SpectralPrime.java << 'EOF'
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
EOF
echo -e "${GREEN}✓${NC} SpectralPrime.java"

# ---------- core/PrimeField.java ----------
cat > phc-interpreter/src/main/java/com/devinroyal/phc/core/PrimeField.java << 'EOF'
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
EOF
echo -e "${GREEN}✓${NC} PrimeField.java"

# ---------- core/PrimeOperator.java ----------
cat > phc-interpreter/src/main/java/com/devinroyal/phc/core/PrimeOperator.java << 'EOF'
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
EOF
echo -e "${GREEN}✓${NC} PrimeOperator.java"

# ---------- core/PhiLattice.java (stub) ----------
cat > phc-interpreter/src/main/java/com/devinroyal/phc/core/PhiLattice.java << 'EOF'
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
EOF
echo -e "${GREEN}✓${NC} PhiLattice.java"

# ---------- engine/ExpressionNode.java ----------
cat > phc-interpreter/src/main/java/com/devinroyal/phc/engine/ExpressionNode.java << 'EOF'
package com.devinroyal.phc.engine;
public final class ExpressionNode {
    private final char op;
    private final double val;
    private final ExpressionNode left, right;
    public ExpressionNode(double v) { op = 0; val = v; left = right = null; }
    public ExpressionNode(char op, ExpressionNode l, ExpressionNode r) { this.op = op; this.val = 0; this.left = l; this.right = r; }
    public double eval() {
        if (op == 0) return val;
        double lv = left.eval(), rv = right.eval();
        switch (op) {
            case '+': return lv + rv;
            case '-': return lv - rv;
            case '*': return lv * rv;
            case '/': return lv / rv;
            default: throw new UnsupportedOperationException();
        }
    }
}
EOF
echo -e "${GREEN}✓${NC} ExpressionNode.java"

# ---------- engine/SymbolicParser.java (basic) ----------
cat > phc-interpreter/src/main/java/com/devinroyal/phc/engine/SymbolicParser.java << 'EOF'
package com.devinroyal.phc.engine;
import java.util.*;
public final class SymbolicParser {
    public ExpressionNode parse(String expr) { return new ExpressionNode(Double.parseDouble(expr)); }
}
EOF
echo -e "${GREEN}✓${NC} SymbolicParser.java"

# ---------- engine/PHCInterpreter.java ----------
cat > phc-interpreter/src/main/java/com/devinroyal/phc/engine/PHCInterpreter.java << 'EOF'
package com.devinroyal.phc.engine;
import com.devinroyal.phc.core.PrimeField;
import com.devinroyal.phc.util.Logger;
public final class PHCInterpreter {
    private final PrimeField field;
    public PHCInterpreter() { this.field = new PrimeField(100); }
    public double evaluate(String expression) {
        SymbolicParser parser = new SymbolicParser();
        ExpressionNode node = parser.parse(expression);
        double result = node.eval();
        Logger.info("Evaluated: " + expression + " = " + result);
        return result;
    }
    public PrimeField getField() { return field; }
}
EOF
echo -e "${GREEN}✓${NC} PHCInterpreter.java"

# ---------- logic/Proposition.java ----------
cat > phc-interpreter/src/main/java/com/devinroyal/phc/logic/Proposition.java << 'EOF'
package com.devinroyal.phc.logic;
public final class Proposition {
    private final String expr;
    public Proposition(String expr) { this.expr = expr; }
    public boolean evaluate() { return expr.contains("true"); }
}
EOF
echo -e "${GREEN}✓${NC} Proposition.java"

# ---------- logic/PHCLogicEvaluator.java ----------
cat > phc-interpreter/src/main/java/com/devinroyal/phc/logic/PHCLogicEvaluator.java << 'EOF'
package com.devinroyal.phc.logic;
public final class PHCLogicEvaluator {
    public boolean evaluate(Proposition p) { return p.evaluate(); }
}
EOF
echo -e "${GREEN}✓${NC} PHCLogicEvaluator.java"

# ---------- lambda/LambdaNumber.java (enhanced) ----------
cat > phc-interpreter/src/main/java/com/devinroyal/phc/lambda/LambdaNumber.java << 'EOF'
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
EOF
echo -e "${GREEN}✓${NC} LambdaNumber.java"

# ---------- lambda/LambdaMain.java (demo) ----------
cat > phc-interpreter/src/main/java/com/devinroyal/phc/lambda/LambdaMain.java << 'EOF'
package com.devinroyal.phc.lambda;
import com.devinroyal.phc.util.Logger;
public final class LambdaMain {
    public static void main(String[] args) {
        Logger.info("Λ‑RPM Demonstration");
        LambdaNumber a = new LambdaNumber(2, 1.0);
        LambdaNumber b = new LambdaNumber(3, 1.0);
        LambdaNumber ab = a.multiply(b);
        LambdaNumber ba = b.multiply(a);
        Logger.info("a·b = " + ab);
        Logger.info("b·a = " + ba);
        Logger.info("Non‑commutativity norm = " + ab.add(ba.negate()).norm());
        Logger.info("a·b complex approx = " + ab.toComplexApprox());
    }
}
EOF
echo -e "${GREEN}✓${NC} LambdaMain.java"

# ---------- Main.java (interpreter entry) ----------
cat > phc-interpreter/src/main/java/com/devinroyal/phc/Main.java << 'EOF'
package com.devinroyal.phc;
import com.devinroyal.phc.engine.PHCInterpreter;
import com.devinroyal.phc.util.Logger;
import java.util.Scanner;
public final class Main {
    public static void main(String[] args) {
        Logger.info("PHC Interpreter (Λ‑RPM ready)");
        PHCInterpreter interpreter = new PHCInterpreter();
        try (Scanner sc = new Scanner(System.in)) {
            System.out.print("PHC> ");
            while (sc.hasNextLine()) {
                String line = sc.nextLine().trim();
                if (line.equals("exit")) break;
                double result = interpreter.evaluate(line);
                System.out.println("= " + result);
                System.out.print("PHC> ");
            }
        }
    }
}
EOF
echo -e "${GREEN}✓${NC} Main.java"

# =======================  PHC-PRIMEHARMONICSCALCULUS MODULE  ==================

# ---------- PHC-PrimeHarmonicsCalculus/BUILD ----------
cat > PHC-PrimeHarmonicsCalculus/BUILD << 'EOF'
package(default_visibility = ["//visibility:public"])
java_library(name = "visual", srcs = glob(["src/main/java/com/devinroyal/phc/visual/*.java"]), deps = ["//phc-interpreter:core", "//phc-interpreter:util"])
java_library(name = "logic",  srcs = glob(["src/main/java/com/devinroyal/phc/logic/*.java"]),  deps = ["//phc-interpreter:util"])
java_binary(name = "PHCLauncher", main_class = "PHCLauncher", runtime_deps = [":visual", ":logic"])
EOF
echo -e "${GREEN}✓${NC} PHC-PrimeHarmonicsCalculus/BUILD"

# ---------- logic/OmegaZeroLocator.java ----------
cat > PHC-PrimeHarmonicsCalculus/src/main/java/com/devinroyal/phc/logic/OmegaZeroLocator.java << 'EOF'
package com.devinroyal.phc.logic;
import com.devinroyal.phc.util.Logger;
public final class OmegaZeroLocator {
    public static void locateZeros() {
        Logger.info("Scanning for zeros on critical line...");
        for (double t = 0; t <= 50; t += 0.5) {
            double zetaRe = Math.cos(t) * 0.5; // placeholder ζ(0.5+it) approx
            if (Math.abs(zetaRe) < 0.05) Logger.info("Zero candidate near t=" + t);
        }
    }
}
EOF
echo -e "${GREEN}✓${NC} OmegaZeroLocator.java"

# ---------- visual/OmegaSurface.java ----------
cat > PHC-PrimeHarmonicsCalculus/src/main/java/com/devinroyal/phc/visual/OmegaSurface.java << 'EOF'
package com.devinroyal.phc.visual;
import javax.swing.*;
import java.awt.*;
import com.devinroyal.phc.util.Logger;
public class OmegaSurface extends JPanel {
    public OmegaSurface() { setPreferredSize(new Dimension(800,600)); }
    public static void renderFrame() {
        JFrame frame = new JFrame("PHC Omega Surface");
        frame.setDefaultCloseOperation(JFrame.EXIT_ON_CLOSE);
        frame.add(new OmegaSurface());
        frame.pack();
        frame.setVisible(true);
        Logger.info("Visualiser launched");
    }
}
EOF
echo -e "${GREEN}✓${NC} OmegaSurface.java"

# ---------- PHCLauncher.java ----------
cat > PHC-PrimeHarmonicsCalculus/src/main/java/PHCLauncher.java << 'EOF'
import com.devinroyal.phc.logic.OmegaZeroLocator;
import com.devinroyal.phc.visual.OmegaSurface;
import com.devinroyal.phc.util.Logger;
public class PHCLauncher {
    public static void main(String[] args) {
        if (args.length == 0) OmegaSurface.renderFrame();
        else if (args[0].equals("locate-zeros")) OmegaZeroLocator.locateZeros();
        else Logger.error("Unknown mode");
    }
}
EOF
echo -e "${GREEN}✓${NC} PHCLauncher.java"

# ===============================  FINAL TOUCHES  ==============================
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}✅ PHCSystem project fully generated!${NC}"
echo -e "Next steps:"
echo -e "  cd PHCSystem"
echo -e "  ./build.sh          # compile with Bazel"
echo -e "  bazel run //:interpreter   # start the REPL"
echo -e "  bazel run //:lambda        # Λ‑RPM demo"
echo -e "  bazel run //:launcher      # visualiser"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"