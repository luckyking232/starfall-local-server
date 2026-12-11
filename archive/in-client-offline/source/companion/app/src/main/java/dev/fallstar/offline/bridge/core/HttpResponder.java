package dev.fallstar.offline.bridge.core;

import java.nio.charset.StandardCharsets;
import java.util.HashMap;
import java.util.Map;

/** 极简 HTTP/1.1 请求解析与响应构造（仅供本机 TLS 服务使用）。 */
public final class HttpResponder {
    public static final class Request {
        public final String method;
        public final String path;
        public final Map<String, String> headers;

        Request(String method, String path, Map<String, String> headers) {
            this.method = method;
            this.path = path;
            this.headers = headers;
        }
    }

    /** 解析请求头（不含 body）； malformed 时返回 null。 */
    public static Request parseHead(byte[] head, int len) {
        String text = new String(head, 0, len, StandardCharsets.ISO_8859_1);
        int lineEnd = text.indexOf("\r\n");
        if (lineEnd <= 0) {
            return null;
        }
        String[] parts = text.substring(0, lineEnd).split(" ");
        if (parts.length < 2) {
            return null;
        }
        String path = parts[1];
        int query = path.indexOf('?');
        if (query >= 0) {
            path = path.substring(0, query);
        }
        Map<String, String> headers = new HashMap<>();
        int pos = lineEnd + 2;
        while (pos < text.length()) {
            int end = text.indexOf("\r\n", pos);
            if (end < 0 || end == pos) {
                break;
            }
            String line = text.substring(pos, end);
            int colon = line.indexOf(':');
            if (colon > 0) {
                headers.put(line.substring(0, colon).trim().toLowerCase(java.util.Locale.ROOT),
                        line.substring(colon + 1).trim());
            }
            pos = end + 2;
        }
        return new Request(parts[0], path, headers);
    }

    public static byte[] buildResponse(int status, String reason, String contentType, byte[] body) {
        String head = "HTTP/1.1 " + status + " " + reason + "\r\n"
                + "Content-Type: " + contentType + "\r\n"
                + "Content-Length: " + body.length + "\r\n"
                + "Connection: close\r\n"
                + "\r\n";
        byte[] headBytes = head.getBytes(StandardCharsets.ISO_8859_1);
        byte[] out = new byte[headBytes.length + body.length];
        System.arraycopy(headBytes, 0, out, 0, headBytes.length);
        System.arraycopy(body, 0, out, headBytes.length, body.length);
        return out;
    }

    /** 路由：GET/HEAD 且路径以 /updateinfo.json 结尾时返回更新信息原始字节，否则 404。 */
    public static byte[] route(Request request, byte[] updateInfoBytes) {
        boolean methodOk = "GET".equals(request.method) || "HEAD".equals(request.method);
        if (methodOk && request.path.endsWith("/updateinfo.json")) {
            byte[] body = "HEAD".equals(request.method) ? new byte[0] : updateInfoBytes;
            byte[] response = buildResponse(200, "OK", "application/json", body);
            if ("HEAD".equals(request.method)) {
                // HEAD 需要携带真实 Content-Length
                String head = "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: "
                        + updateInfoBytes.length + "\r\nConnection: close\r\n\r\n";
                return head.getBytes(StandardCharsets.ISO_8859_1);
            }
            return response;
        }
        return buildResponse(404, "Not Found", "text/plain", "not found".getBytes(StandardCharsets.UTF_8));
    }
}
