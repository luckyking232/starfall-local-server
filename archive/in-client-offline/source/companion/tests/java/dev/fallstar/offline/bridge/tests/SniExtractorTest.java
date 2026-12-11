package dev.fallstar.offline.bridge.tests;

import dev.fallstar.offline.bridge.core.SniExtractor;

final class SniExtractorTest {
    private static final String HELLO_SNI =
            "16030100510100004d0303000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f0000041301130201000020000000170015000012656c7069732e313739393563646e2e636f6d0010000200";
    private static final String HELLO_SNI_SPLIT =
            "16030100280100004d0303000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f00001603010029041301130201000020000000170015000012656c7069732e313739393563646e2e636f6d0010000200";
    private static final String HELLO_OTHER =
            "160301004a010000460303000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f000004130113020100001900000010000e00000b6578616d706c652e636f6d0010000200";
    private static final String HELLO_NOSNI =
            "1603010036010000320303000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f00000413011302010000050010000100";

    static void run() {
        SniExtractor hit = new SniExtractor();
        byte[] hello = Assert.hex(HELLO_SNI);
        hit.feed(hello, 0, hello.length);
        SniExtractor.Result result = hit.poll();
        Assert.equals(SniExtractor.Status.FOUND, result.status, "提取到 SNI");
        Assert.equals("elpis.17995cdn.com", result.host, "SNI 主机名");

        // 逐字节喂入
        SniExtractor drip = new SniExtractor();
        for (int i = 0; i < hello.length; i++) {
            drip.feed(hello, i, 1);
            if (i < hello.length - 1) {
                Assert.equals(SniExtractor.Status.NEED_MORE, drip.poll().status, "未喂完时应 NEED_MORE");
            }
        }
        Assert.equals(SniExtractor.Status.FOUND, drip.poll().status, "逐字节喂入后提取成功");

        // 跨 record 分片
        SniExtractor split = new SniExtractor();
        byte[] splitHello = Assert.hex(HELLO_SNI_SPLIT);
        split.feed(splitHello, 0, splitHello.length);
        SniExtractor.Result splitResult = split.poll();
        Assert.equals(SniExtractor.Status.FOUND, splitResult.status, "跨 record 分片提取成功");
        Assert.equals("elpis.17995cdn.com", splitResult.host, "分片 SNI 主机名");

        SniExtractor other = new SniExtractor();
        byte[] otherHello = Assert.hex(HELLO_OTHER);
        other.feed(otherHello, 0, otherHello.length);
        SniExtractor.Result otherResult = other.poll();
        Assert.equals(SniExtractor.Status.FOUND, otherResult.status, "其他域名也可提取");
        Assert.equals("example.com", otherResult.host, "其他域名");

        SniExtractor noSni = new SniExtractor();
        byte[] noSniHello = Assert.hex(HELLO_NOSNI);
        noSni.feed(noSniHello, 0, noSniHello.length);
        Assert.equals(SniExtractor.Status.NO_SNI, noSni.poll().status, "无 SNI");

        SniExtractor garbage = new SniExtractor();
        byte[] junk = "GET / HTTP/1.1\r\n\r\n".getBytes(java.nio.charset.StandardCharsets.US_ASCII);
        garbage.feed(junk, 0, junk.length);
        Assert.equals(SniExtractor.Status.NOT_TLS, garbage.poll().status, "非 TLS 流量");
    }
}
