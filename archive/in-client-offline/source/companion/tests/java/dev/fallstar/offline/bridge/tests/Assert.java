package dev.fallstar.offline.bridge.tests;

final class Assert {
    static void isTrue(boolean condition, String message) {
        if (!condition) {
            throw new AssertionError(message);
        }
    }

    static void equals(Object expected, Object actual, String message) {
        if (expected == null ? actual != null : !expected.equals(actual)) {
            throw new AssertionError(message + "：期望=" + expected + " 实际=" + actual);
        }
    }

    static void equals(long expected, long actual, String message) {
        if (expected != actual) {
            throw new AssertionError(message + "：期望=" + expected + " 实际=" + actual);
        }
    }

    static void arrayEquals(byte[] expected, byte[] actual, String message) {
        if (!java.util.Arrays.equals(expected, actual)) {
            throw new AssertionError(message + "：字节不一致（期望 " + expected.length
                    + " 字节，实际 " + (actual == null ? -1 : actual.length) + " 字节）");
        }
    }

    static byte[] hex(String hex) {
        int len = hex.length() / 2;
        byte[] out = new byte[len];
        for (int i = 0; i < len; i++) {
            out[i] = (byte) Integer.parseInt(hex.substring(i * 2, i * 2 + 2), 16);
        }
        return out;
    }
}
