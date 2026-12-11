package dev.fallstar.standalone;

import android.content.res.AssetManager;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.IOException;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.List;

final class ResourceManifest {
    private static final String ASSET = "offline/manifest.json";

    private ResourceManifest() {}

    static ResourcePreparer.Release read(AssetManager assets) throws IOException {
        try (InputStream input = assets.open(ASSET, AssetManager.ACCESS_STREAMING)) {
            JSONObject manifest = HostJson.object(AtomicFiles.readUtf8(input));
            if (HostJson.integer(manifest, "schema") != 1) {
                throw new IOException("资源清单版本不受支持");
            }
            JSONArray files = manifest.getJSONArray("files");
            List<ResourcePreparer.Entry> entries = new ArrayList<>(files.length());
            for (int index = 0; index < files.length(); index++) {
                JSONObject file = files.getJSONObject(index);
                entries.add(new ResourcePreparer.Entry(
                        HostJson.string(file, "asset"), HostJson.string(file, "path"),
                        HostJson.integer(file, "size"), HostJson.string(file, "sha256")));
            }
            return new ResourcePreparer.Release(
                    HostJson.string(manifest, "resourceVersion"), HostJson.string(manifest, "releaseId"), entries);
        } catch (JSONException error) {
            throw new IOException("资源清单格式错误：" + error.getMessage(), error);
        }
    }
}
