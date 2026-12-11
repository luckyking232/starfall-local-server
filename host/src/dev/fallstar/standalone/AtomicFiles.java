package dev.fallstar.standalone;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;

final class AtomicFiles {
    private AtomicFiles() {}

    interface Replace {
        void move(File temporary, File target) throws IOException;
    }

    static File containedFile(File canonicalRoot, String relative) throws IOException {
        File file = new File(canonicalRoot, relative);
        if (!file.getPath().startsWith(canonicalRoot.getPath() + File.separator)
                || !file.equals(file.getCanonicalFile())) {
            throw new IOException("unsafe output path: " + relative);
        }
        return file;
    }

    static void requireDirectory(File directory) throws IOException {
        if (!directory.isDirectory() && !directory.mkdirs() && !directory.isDirectory()) {
            throw new IOException("cannot create directory: " + directory);
        }
    }

    static void removeFile(File file) throws IOException {
        if (file.exists() && (!file.isFile() || !file.delete())) {
            throw new IOException("cannot remove preparation file: " + file);
        }
    }

    static void writeAndSync(File file, byte[] contents) throws IOException {
        try (FileOutputStream output = new FileOutputStream(file)) {
            output.write(contents);
            output.getFD().sync();
        }
    }

    static String readUtf8(File file) throws IOException {
        return new String(readBytes(file), StandardCharsets.UTF_8);
    }

    static byte[] readBytes(File file) throws IOException {
        try (InputStream input = new FileInputStream(file)) {
            return readBytes(input);
        }
    }

    static String readUtf8(InputStream input) throws IOException {
        return new String(readBytes(input), StandardCharsets.UTF_8);
    }

    private static byte[] readBytes(InputStream input) throws IOException {
        ByteArrayOutputStream result = new ByteArrayOutputStream();
        byte[] buffer = new byte[16 * 1024];
        int count;
        while ((count = input.read(buffer)) != -1) {
            result.write(buffer, 0, count);
        }
        return result.toByteArray();
    }
}
