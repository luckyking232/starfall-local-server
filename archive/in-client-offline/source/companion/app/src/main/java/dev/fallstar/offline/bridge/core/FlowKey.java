package dev.fallstar.offline.bridge.core;

/** 一条 TCP 流在 TUN 视角下的四元组（客户端 → 服务器方向）。 */
public final class FlowKey {
    public final int clientIp;
    public final int clientPort;
    public final int serverIp;
    public final int serverPort;

    public FlowKey(int clientIp, int clientPort, int serverIp, int serverPort) {
        this.clientIp = clientIp;
        this.clientPort = clientPort;
        this.serverIp = serverIp;
        this.serverPort = serverPort;
    }

    @Override
    public boolean equals(Object o) {
        if (!(o instanceof FlowKey)) {
            return false;
        }
        FlowKey k = (FlowKey) o;
        return clientIp == k.clientIp && clientPort == k.clientPort
                && serverIp == k.serverIp && serverPort == k.serverPort;
    }

    @Override
    public int hashCode() {
        return clientIp ^ (clientPort * 31) ^ (serverIp * 17) ^ (serverPort * 7);
    }

    @Override
    public String toString() {
        return IPv4Packet.dotted(clientIp) + ":" + clientPort
                + "->" + IPv4Packet.dotted(serverIp) + ":" + serverPort;
    }
}
