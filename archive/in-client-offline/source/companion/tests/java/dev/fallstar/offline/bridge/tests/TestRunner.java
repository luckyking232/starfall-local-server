package dev.fallstar.offline.bridge.tests;

import java.io.File;

/** 主机侧测试入口：无第三方依赖，直接 java 运行。 */
public final class TestRunner {
    public static void main(String[] args) throws Exception {
        if (args.length < 3) {
            System.err.println("用法: TestRunner <测试用p12> <p12密码> <updateinfo.json路径>");
            System.exit(2);
        }
        File pkcs12 = new File(args[0]);
        String password = args[1];
        File updateInfo = new File(args[2]);

        int passed = 0;
        int failed = 0;
        String[] names = {
                "IPv4PacketTest", "TcpSegmentTest", "UdpDatagramTest", "SniExtractorTest",
                "HttpResponderTest", "TcpEngineTest", "DnsResponderTest", "UdpDnsProxyTest", "BridgeTlsServerTest",
                "LaunchPlanTest",
        };
        for (String name : names) {
            try {
                runOne(name, pkcs12, password, updateInfo);
                passed++;
                System.out.println("PASS " + name);
            } catch (Throwable t) {
                failed++;
                System.out.println("FAIL " + name + " -> " + t);
                t.printStackTrace(System.out);
            }
        }
        System.out.println("结果: " + passed + " 通过, " + failed + " 失败");
        System.exit(failed == 0 ? 0 : 1);
    }

    private static void runOne(String name, File pkcs12, String password, File updateInfo)
            throws Exception {
        switch (name) {
            case "IPv4PacketTest":
                IPv4PacketTest.run();
                break;
            case "TcpSegmentTest":
                TcpSegmentTest.run();
                break;
            case "UdpDatagramTest":
                UdpDatagramTest.run();
                break;
            case "DnsResponderTest":
                DnsResponderTest.run();
                break;
            case "UdpDnsProxyTest":
                UdpDnsProxyTest.run();
                break;
            case "SniExtractorTest":
                SniExtractorTest.run();
                break;
            case "HttpResponderTest":
                HttpResponderTest.run();
                break;
            case "TcpEngineTest":
                TcpEngineTest.run();
                break;
            case "BridgeTlsServerTest":
                BridgeTlsServerTest.run(pkcs12, password, updateInfo);
                break;
            case "LaunchPlanTest":
                LaunchPlanTest.run();
                break;
            default:
                throw new IllegalArgumentException(name);
        }
    }
}
