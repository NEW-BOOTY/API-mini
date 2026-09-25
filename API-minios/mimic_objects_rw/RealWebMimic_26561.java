import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.util.*;
import java.util.logging.*;

/**
 * RealWebMimic — READ + WRITE (WRITE=true)
 * Target: https://gemini.google.com/u/1/app?utm_source=app_launcher&utm_medium=owned&utm_campaign=base_all
 */
public class RealWebMimic_26561 {
    private static final Logger LOG = Logger.getLogger("RealWebMimic_26561");
    private final String targetUrl;

    public RealWebMimic_26561(String url) {
        this.targetUrl = url;
        LOG.info("Initialized web mimic for: " + url);
    }

    // ========== READ OPERATIONS ==========
    public Map<String, List<String>> getHeaders() throws IOException {
        URL url = new URL(targetUrl);
        HttpURLConnection conn = (HttpURLConnection) url.openConnection();
        conn.setRequestMethod("HEAD");
        conn.setInstanceFollowRedirects(true);
        conn.setConnectTimeout(8000);
        Map<String, List<String>> headers = conn.getHeaderFields();
        conn.disconnect();
        return headers;
    }

    public String fetchBody(int maxBytes) throws IOException {
        URL url = new URL(targetUrl);
        HttpURLConnection conn = (HttpURLConnection) url.openConnection();
        conn.setRequestMethod("GET");
        conn.setInstanceFollowRedirects(true);
        conn.setConnectTimeout(8000);
        conn.setReadTimeout(8000);
        try (BufferedReader r = new BufferedReader(new InputStreamReader(conn.getInputStream()))) {
            StringBuilder sb = new StringBuilder();
            String line;
            int count = 0;
            while ((line = r.readLine()) != null && count < maxBytes) {
                sb.append(line).append("\n");
                count += line.length();
            }
            return sb.toString();
        } finally {
            conn.disconnect();
        }
    }

    public int getStatusCode() throws IOException {
        URL url = new URL(targetUrl);
        HttpURLConnection conn = (HttpURLConnection) url.openConnection();
        conn.setRequestMethod("HEAD");
        conn.setInstanceFollowRedirects(true);
        int code = conn.getResponseCode();
        conn.disconnect();
        return code;
    }

    public void downloadFile(Path destination) throws IOException {
        URL url = new URL(targetUrl);
        try (InputStream in = url.openStream()) {
            Files.copy(in, destination, StandardCopyOption.REPLACE_EXISTING);
        }
        LOG.info("Downloaded to " + destination);
    }

    
    // ========== WRITE OPERATIONS ==========
    public int post(String body, String contentType) throws IOException {
        return send("POST", body, contentType);
    }
    public int put(String body, String contentType) throws IOException {
        return send("PUT", body, contentType);
    }
    public int delete() throws IOException {
        HttpURLConnection conn = openConnection("DELETE");
        int code = conn.getResponseCode();
        conn.disconnect();
        return code;
    }
    public int uploadFile(Path file) throws IOException {
        URL url = new URL(targetUrl);
        HttpURLConnection conn = (HttpURLConnection) url.openConnection();
        conn.setRequestMethod("POST");
        conn.setDoOutput(true);
        conn.setRequestProperty("Content-Type", "application/octet-stream");
        try (OutputStream os = conn.getOutputStream(); InputStream is = Files.newInputStream(file)) {
            is.transferTo(os);
        }
        int code = conn.getResponseCode();
        conn.disconnect();
        return code;
    }
    private int send(String method, String body, String contentType) throws IOException {
        HttpURLConnection conn = openConnection(method);
        conn.setDoOutput(true);
        conn.setRequestProperty("Content-Type", contentType);
        try (OutputStream os = conn.getOutputStream()) {
            os.write(body.getBytes(StandardCharsets.UTF_8));
        }
        int code = conn.getResponseCode();
        conn.disconnect();
        return code;
    }
    private HttpURLConnection openConnection(String method) throws IOException {
        URL url = new URL(targetUrl);
        HttpURLConnection conn = (HttpURLConnection) url.openConnection();
        conn.setRequestMethod(method);
        conn.setInstanceFollowRedirects(true);
        conn.setConnectTimeout(10000);
        conn.setReadTimeout(10000);
        return conn;
    }


    public void awareness() {
        System.out.println("I am aware I am aimed at [WEB]: " + targetUrl);
    }

    public static void main(String[] args) throws Exception {
        RealWebMimic_26561 mimic = new RealWebMimic_26561("https://gemini.google.com/u/1/app?utm_source=app_launcher&utm_medium=owned&utm_campaign=base_all");
        mimic.awareness();
        System.out.println("Status: " + mimic.getStatusCode());
        System.out.println("Body snippet:\n" + mimic.fetchBody(200));
    }
}
