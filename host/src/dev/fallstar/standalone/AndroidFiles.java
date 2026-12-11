package dev.fallstar.standalone;

import android.content.Context;
import android.system.ErrnoException;
import android.system.Os;

import java.io.File;
import java.io.IOException;

final class AndroidFiles {
    private AndroidFiles() {}

    static File persistentRoot(Context context) throws IOException {
        File root = context.getExternalFilesDir(null);
        if (root == null) throw new IOException("无法访问游戏的应用数据目录");
        return root.getCanonicalFile();
    }

    static void replace(File temporary, File target) throws IOException {
        try {
            Os.rename(temporary.getPath(), target.getPath());
        } catch (ErrnoException error) {
            throw new IOException(error.getMessage(), error);
        }
    }
}
