/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.visual;

import com.devinroyal.phc.export.DataExporters;
import java.awt.Desktop;
import java.io.IOException;
import java.net.URI;
import java.nio.file.Files;
import java.nio.file.Path;

public final class WebGLExporter {
    private WebGLExporter() {}

    public static Path prepare(final Path projectRoot, final boolean openBrowser) throws IOException {
        final Path webglDir = projectRoot.resolve("webgl");
        final Path dataDir = webglDir.resolve("data");
        Files.createDirectories(dataDir);
        DataExporters.exportHarmonics(dataDir.resolve("phc-signal.json"), 250, 0.0, 80.0, 0.08, "json");
        final Path index = webglDir.resolve("index.html");
        if (openBrowser && Desktop.isDesktopSupported()) {
            try {
                Desktop.getDesktop().browse(index.toUri());
            } catch (UnsupportedOperationException ignored) {
                // Browser launch is optional; caller receives path either way.
            }
        }
        return index;
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
