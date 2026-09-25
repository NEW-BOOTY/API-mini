import mimics.WebMimic;
public class MimicLauncher {
    public static void main(String[] args) throws Exception {
        if (args.length < 2) {
            System.out.println("Usage: MimicLauncher <type> <target> [actions]");
            return;
        }
        if (args[0].equals("web")) {
            WebMimic w = new WebMimic(args[1]);
            System.out.println(w.fetch());
        }
    }
}
