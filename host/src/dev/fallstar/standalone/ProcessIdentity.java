package dev.fallstar.standalone;

import java.io.File;
import java.io.IOException;

final class ProcessIdentity {
    final int pid;
    final String processStart;

    private ProcessIdentity(int pid, String processStart) {
        this.pid = pid;
        this.processStart = processStart;
    }

    static ProcessIdentity read(File source, int expectedPid) throws IOException {
        String stat;
        try {
            stat = AtomicFiles.readUtf8(source);
        } catch (IOException error) {
            throw new IOException("cannot read current process identity", error);
        }

        int open = stat.indexOf('(');
        int close = stat.lastIndexOf(')');
        if (open < 1 || close < open || close + 1 >= stat.length()
                || !Character.isWhitespace(stat.charAt(close + 1))) {
            throw new IOException("invalid current process identity");
        }
        String pid = stat.substring(0, open).trim();
        if (expectedPid <= 0 || !pid.equals(Integer.toString(expectedPid))) {
            throw new IOException("current process identity PID mismatch");
        }

        // Fields following comm start at stat field 3. The comm field itself may contain ')'.
        String[] tail = stat.substring(close + 1).trim().split("\\s+");
        int processStartIndex = 22 - 3;
        if (tail.length <= processStartIndex || !tail[processStartIndex].matches("[0-9]+")) {
            throw new IOException("invalid current process identity start time");
        }
        return new ProcessIdentity(expectedPid, tail[processStartIndex]);
    }
}
