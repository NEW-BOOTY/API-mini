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
