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
