package mimics;
import java.io.*;
import java.net.*;

public class WebMimic {
    private String url;
    public WebMimic(String url) { this.url = url; }
    public String fetch() throws IOException {
        HttpURLConnection conn = (HttpURLConnection) new URL(url).openConnection();
        return new String(conn.getInputStream().readAllBytes());
    }
    public int post(String data) throws IOException {
        HttpURLConnection conn = (HttpURLConnection) new URL(url).openConnection();
        conn.setRequestMethod("POST");
        conn.setDoOutput(true);
        conn.getOutputStream().write(data.getBytes());
        return conn.getResponseCode();
    }
}
