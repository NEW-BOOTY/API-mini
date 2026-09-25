#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
# PHCSystem Visualizer Hotfix — fixes Java Swing serialization warnings under -Werror.
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
IFS=$'\n\t'
ROOT="$(pwd)"
TARGET="$ROOT/src/main/java/com/devinroyal/phc/visual/PHCVisualizer.java"
if [[ ! -f "$TARGET" ]]; then
  echo "[PHC-HOTFIX][ERROR] Run this from the PHCSystem root. Missing: $TARGET" >&2
  exit 1
fi
mkdir -p "$ROOT/.phc_hotfix_backup"
cp "$TARGET" "$ROOT/.phc_hotfix_backup/PHCVisualizer.java.$(date +%Y%m%d_%H%M%S).bak"
cat > "$TARGET" <<'JAVA'
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.visual;

import com.devinroyal.phc.core.PrimeHarmonicAnalyzer;
import java.awt.Color;
import java.awt.Dimension;
import java.awt.Graphics;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.io.Serial;
import javax.swing.JFrame;
import javax.swing.JPanel;
import javax.swing.SwingUtilities;

public final class PHCVisualizer {
    private PHCVisualizer() {}

    public static void launch() {
        SwingUtilities.invokeLater(() -> {
            final JFrame frame = new JFrame("PHCSystem Prime Harmonics Visualizer");
            frame.setDefaultCloseOperation(JFrame.EXIT_ON_CLOSE);
            frame.setContentPane(new HarmonicPanel());
            frame.pack();
            frame.setLocationRelativeTo(null);
            frame.setVisible(true);
        });
    }

    private static final class HarmonicPanel extends JPanel {
        @Serial
        private static final long serialVersionUID = 2026050101L;
        private transient PrimeHarmonicAnalyzer analyzer;

        private HarmonicPanel() {
            this.analyzer = new PrimeHarmonicAnalyzer();
            setPreferredSize(new Dimension(960, 540));
            setBackground(Color.BLACK);
        }

        @Override
        protected void paintComponent(final Graphics graphics) {
            super.paintComponent(graphics);
            final Graphics2D g = (Graphics2D) graphics.create();
            try {
                g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
                g.setColor(new Color(32, 255, 180));
                final PrimeHarmonicAnalyzer localAnalyzer = analyzer();
                final int midY = getHeight() / 2;
                int previousX = 0;
                int previousY = midY;
                for (int x = 0; x < getWidth(); x++) {
                    final double t = x / 28.0;
                    final double signal = localAnalyzer.analyze(150, t).signal;
                    final int y = midY - (int) Math.round(signal * 42.0);
                    g.drawLine(previousX, previousY, x, y);
                    previousX = x;
                    previousY = y;
                }
                g.setColor(Color.WHITE);
                g.drawString("Prime harmonic signal over t using primes <= 150", 20, 28);
            } finally {
                g.dispose();
            }
        }

        private PrimeHarmonicAnalyzer analyzer() {
            if (analyzer == null) {
                analyzer = new PrimeHarmonicAnalyzer();
            }
            return analyzer;
        }
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
JAVA
if [[ -x "$ROOT/build.sh" ]]; then
  "$ROOT/build.sh"
else
  mkdir -p "$ROOT/build/classes"
  find "$ROOT/src/main/java" -name '*.java' -print0 | xargs -0 javac -Xlint:all -Werror -d "$ROOT/build/classes"
fi
echo "[PHC-HOTFIX] Visualizer fixed and build completed."
# Copyright © 2026, Devin B. Royal. All rights reserved.
