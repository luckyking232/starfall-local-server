package dev.fallstar.offline.bridge.tests;

import java.nio.charset.StandardCharsets;

import dev.fallstar.offline.bridge.core.HttpResponder;

final class HttpResponderTest {
    private static HttpResponder.Request parse(String request) {
        byte[] bytes = request.getBytes(StandardCharsets.US_ASCII);
        return HttpResponder.parseHead(bytes, bytes.length);
    }

    static void run() {
        byte[] updateInfo = "{\"timestamp\":1}".getBytes(StandardCharsets.UTF_8);

        HttpResponder.Request get = parse("GET /Android/UpdateInfo/updateinfo.json HTTP/1.1\r\n"
                + "Host: elpis.17995cdn.com\r\nAccept: */*\r\n");
        Assert.isTrue(get != null, "GET 解析成功");
        Assert.equals("GET", get.method, "方法");
        Assert.equals("/Android/UpdateInfo/updateinfo.json", get.path, "路径");
        Assert.equals("elpis.17995cdn.com", get.headers.get("host"), "Host 头");

        byte[] ok = HttpResponder.route(get, updateInfo);
        String okText = new String(ok, StandardCharsets.ISO_8859_1);
        Assert.isTrue(okText.startsWith("HTTP/1.1 200 OK\r\n"), "200 状态行");
        Assert.isTrue(okText.contains("Content-Length: " + updateInfo.length + "\r\n"), "Content-Length");
        Assert.isTrue(okText.endsWith(new String(updateInfo, StandardCharsets.ISO_8859_1)),
                "响应体为原始字节");

        HttpResponder.Request head = parse("HEAD /x/updateinfo.json HTTP/1.1\r\n\r\n");
        String headText = new String(HttpResponder.route(head, updateInfo), StandardCharsets.ISO_8859_1);
        Assert.isTrue(headText.contains("Content-Length: " + updateInfo.length), "HEAD 带真实长度");
        Assert.isTrue(headText.endsWith("\r\n\r\n"), "HEAD 无响应体");

        HttpResponder.Request other = parse("GET /Android/Bundles/abc.bundle HTTP/1.1\r\n\r\n");
        Assert.isTrue(new String(HttpResponder.route(other, updateInfo), StandardCharsets.ISO_8859_1)
                .startsWith("HTTP/1.1 404"), "非 updateinfo 路径 404");

        HttpResponder.Request withQuery = parse("GET /a/updateinfo.json?ts=1 HTTP/1.1\r\n\r\n");
        Assert.equals("/a/updateinfo.json", withQuery.path, "查询串剥离");

        Assert.isTrue(HttpResponder.parseHead("garbage".getBytes(StandardCharsets.US_ASCII), 7) == null,
                "畸形请求拒绝");
    }
}
