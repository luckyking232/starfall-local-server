#include "native_activity_abi.h"

#define JN (*env)
#define CHECK(result) do { if (!(result) || JN->ExceptionCheck(env)) goto failure; } while (0)

/* NativeActivity calls onCreate on the app's main thread. The linker keeps
 * this library resident, and this reference keeps its plugin loader alive.
 * The cache never stores an Activity or JNIEnv.
 */
static jclass bootstrap_class;
static jmethodID bootstrap_start;

static void log_message(JNIEnv *env, jboolean error, const char *message) {
    if (JN->PushLocalFrame(env, 8) < 0) {
        JN->ExceptionDescribe(env);
        return;
    }
    jclass log = JN->FindClass(env, "android/util/Log");
    CHECK(log);
    jmethodID method = JN->GetStaticMethodID(env, log, error ? "e" : "i",
                                           "(Ljava/lang/String;Ljava/lang/String;)I");
    CHECK(method);
    jstring tag = JN->NewStringUTF(env, "StarfallBootstrap");
    CHECK(tag);
    jstring text = JN->NewStringUTF(env, message);
    CHECK(text);
    JN->CallStaticIntMethod(env, log, method, tag, text);
failure:
    if (JN->ExceptionCheck(env)) JN->ExceptionDescribe(env);
    JN->PopLocalFrame(env, NULL);
}

static void close_stream(JNIEnv *env, jobject stream, jmethodID close) {
    if (stream == NULL || close == NULL) return;
    JN->CallVoidMethod(env, stream, close);
    if (JN->ExceptionCheck(env)) JN->ExceptionDescribe(env);
}

static void show_bootstrap_error(JNIEnv *env, jobject activity) {
    jclass toast = JN->FindClass(env, "android/widget/Toast");
    CHECK(toast);
    jmethodID make = JN->GetStaticMethodID(env, toast, "makeText",
            "(Landroid/content/Context;Ljava/lang/CharSequence;I)Landroid/widget/Toast;");
    CHECK(make);
    jmethodID show = JN->GetMethodID(env, toast, "show", "()V");
    CHECK(show);
    jstring message = JN->NewStringUTF(env, "星落单机版启动失败，请重新打开。");
    CHECK(message);
    jobject notification = JN->CallStaticObjectMethod(env, toast, make, activity, message, (jint) 1);
    CHECK(notification);
    JN->CallVoidMethod(env, notification, show);
failure:
    if (JN->ExceptionCheck(env)) JN->ExceptionDescribe(env);
}

static jstring copy_plugin(JNIEnv *env, jobject activity, jclass context) {
    const char *stage = "copy plugin: open application code cache";
    jobject input = NULL;
    jobject output = NULL;
    jobject pending = NULL;
    jmethodID input_close = NULL;
    jmethodID output_close = NULL;
    jmethodID delete_file = NULL;

    jmethodID get_cache = JN->GetMethodID(env, context, "getCodeCacheDir", "()Ljava/io/File;");
    CHECK(get_cache);
    jobject cache = JN->CallObjectMethod(env, activity, get_cache);
    CHECK(cache);
    jclass file = JN->FindClass(env, "java/io/File");
    CHECK(file);
    jmethodID file_at = JN->GetMethodID(env, file, "<init>", "(Ljava/io/File;Ljava/lang/String;)V");
    CHECK(file_at);
    jmethodID file_exists = JN->GetMethodID(env, file, "exists", "()Z");
    CHECK(file_exists);
    jmethodID create_file = JN->GetMethodID(env, file, "createNewFile", "()Z");
    CHECK(create_file);
    delete_file = JN->GetMethodID(env, file, "delete", "()Z");
    CHECK(delete_file);
    jstring pending_name = JN->NewStringUTF(env, "starfall-host.dex.pending");
    CHECK(pending_name);
    pending = JN->NewObject(env, file, file_at, cache, pending_name);
    CHECK(pending);
    jboolean stale_pending = JN->CallBooleanMethod(env, pending, file_exists);
    CHECK(JNI_TRUE);
    if (stale_pending == JNI_TRUE) {
        CHECK(JN->CallBooleanMethod(env, pending, delete_file) == JNI_TRUE);
    }
    CHECK(JN->CallBooleanMethod(env, pending, create_file) == JNI_TRUE);

    stage = "copy plugin: open APK asset";
    jmethodID get_assets = JN->GetMethodID(env, context, "getAssets", "()Landroid/content/res/AssetManager;");
    CHECK(get_assets);
    jobject assets = JN->CallObjectMethod(env, activity, get_assets);
    CHECK(assets);
    jclass asset_manager = JN->FindClass(env, "android/content/res/AssetManager");
    CHECK(asset_manager);
    jmethodID open_asset = JN->GetMethodID(env, asset_manager, "open", "(Ljava/lang/String;I)Ljava/io/InputStream;");
    CHECK(open_asset);
    jclass input_stream = JN->FindClass(env, "java/io/InputStream");
    CHECK(input_stream);
    input_close = JN->GetMethodID(env, input_stream, "close", "()V");
    CHECK(input_close);
    jmethodID read = JN->GetMethodID(env, input_stream, "read", "([B)I");
    CHECK(read);
    jstring asset = JN->NewStringUTF(env, "offline/host.dex");
    CHECK(asset);
    input = JN->CallObjectMethod(env, assets, open_asset, asset, (jint) 2); /* ACCESS_STREAMING */
    CHECK(input);

    stage = "copy plugin: open output and set read-only";
    jclass output_stream = JN->FindClass(env, "java/io/FileOutputStream");
    CHECK(output_stream);
    jmethodID open_output = JN->GetMethodID(env, output_stream, "<init>", "(Ljava/io/File;)V");
    CHECK(open_output);
    output_close = JN->GetMethodID(env, output_stream, "close", "()V");
    CHECK(output_close);
    jmethodID write = JN->GetMethodID(env, output_stream, "write", "([BII)V");
    CHECK(write);
    jmethodID set_read_only = JN->GetMethodID(env, file, "setReadOnly", "()Z");
    CHECK(set_read_only);
    output = JN->NewObject(env, output_stream, open_output, pending);
    CHECK(output);
    CHECK(JN->CallBooleanMethod(env, pending, set_read_only) == JNI_TRUE);

    stage = "copy plugin: copy and sync bytes";
    jbyteArray buffer = JN->NewByteArray(env, 8192);
    CHECK(buffer);
    for (;;) {
        jint count = JN->CallIntMethod(env, input, read, buffer);
        CHECK(count != 0);
        if (count < 0) break;
        JN->CallVoidMethod(env, output, write, buffer, (jint) 0, count);
        CHECK(JNI_TRUE);
    }
    jmethodID get_descriptor = JN->GetMethodID(env, output_stream, "getFD", "()Ljava/io/FileDescriptor;");
    CHECK(get_descriptor);
    jobject descriptor = JN->CallObjectMethod(env, output, get_descriptor);
    CHECK(descriptor);
    jclass descriptor_class = JN->FindClass(env, "java/io/FileDescriptor");
    CHECK(descriptor_class);
    jmethodID sync = JN->GetMethodID(env, descriptor_class, "sync", "()V");
    CHECK(sync);
    JN->CallVoidMethod(env, descriptor, sync);
    CHECK(JNI_TRUE);
    stage = "copy plugin: close streams";
    JN->CallVoidMethod(env, output, output_close);
    output = NULL;
    CHECK(JNI_TRUE);
    JN->CallVoidMethod(env, input, input_close);
    input = NULL;
    CHECK(JNI_TRUE);

    stage = "copy plugin: publish read-only host.dex";
    jstring filename = JN->NewStringUTF(env, "host.dex");
    CHECK(filename);
    jobject target = JN->NewObject(env, file, file_at, cache, filename);
    CHECK(target);
    jmethodID path_of = JN->GetMethodID(env, file, "getAbsolutePath", "()Ljava/lang/String;");
    CHECK(path_of);
    jstring path = JN->CallObjectMethod(env, target, path_of);
    CHECK(path);
    jmethodID rename_file = JN->GetMethodID(env, file, "renameTo", "(Ljava/io/File;)Z");
    CHECK(rename_file);
    /* A cold start replaces the directory entry, leaving any previously
     * mapped inode untouched. Warm starts bypass the copy altogether.
     */
    CHECK(JN->CallBooleanMethod(env, pending, rename_file, target) == JNI_TRUE);
    log_message(env, JNI_FALSE, "copy plugin complete");
    return path;

failure:
    if (JN->ExceptionCheck(env)) JN->ExceptionDescribe(env);
    log_message(env, JNI_TRUE, stage);
    close_stream(env, output, output_close);
    close_stream(env, input, input_close);
    if (pending != NULL && delete_file != NULL) {
        JN->CallBooleanMethod(env, pending, delete_file);
        if (JN->ExceptionCheck(env)) JN->ExceptionDescribe(env);
    }
    return NULL;
}

static jboolean load_plugin(JNIEnv *env, jobject activity, jclass context, jstring path) {
    const char *stage = "ClassLoader: get actual application paths";
    jmethodID get_loader = JN->GetMethodID(env, context, "getClassLoader", "()Ljava/lang/ClassLoader;");
    CHECK(get_loader);
    jobject parent = JN->CallObjectMethod(env, activity, get_loader);
    CHECK(parent);
    jmethodID get_info = JN->GetMethodID(env, context, "getApplicationInfo",
                                         "()Landroid/content/pm/ApplicationInfo;");
    CHECK(get_info);
    jobject info = JN->CallObjectMethod(env, activity, get_info);
    CHECK(info);
    jclass info_class = JN->FindClass(env, "android/content/pm/ApplicationInfo");
    CHECK(info_class);
    jfieldID library_field = JN->GetFieldID(env, info_class, "nativeLibraryDir", "Ljava/lang/String;");
    CHECK(library_field);
    jstring libraries = JN->GetObjectField(env, info, library_field);
    CHECK(libraries);
    jmethodID get_cache = JN->GetMethodID(env, context, "getCodeCacheDir", "()Ljava/io/File;");
    CHECK(get_cache);
    jobject cache = JN->CallObjectMethod(env, activity, get_cache);
    CHECK(cache);
    jclass file = JN->FindClass(env, "java/io/File");
    CHECK(file);
    jmethodID path_of = JN->GetMethodID(env, file, "getAbsolutePath", "()Ljava/lang/String;");
    CHECK(path_of);
    jstring cache_path = JN->CallObjectMethod(env, cache, path_of);
    CHECK(cache_path);

    stage = "ClassLoader: create DexClassLoader";
    jclass dex_loader = JN->FindClass(env, "dalvik/system/DexClassLoader");
    CHECK(dex_loader);
    jmethodID make_loader = JN->GetMethodID(env, dex_loader, "<init>",
            "(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/ClassLoader;)V");
    CHECK(make_loader);
    jobject loader = JN->NewObject(env, dex_loader, make_loader, path, cache_path, libraries, parent);
    CHECK(loader);
    stage = "ClassLoader: load NativeBootstrap";
    jmethodID load_class = JN->GetMethodID(env, dex_loader, "loadClass", "(Ljava/lang/String;)Ljava/lang/Class;");
    CHECK(load_class);
    jstring name = JN->NewStringUTF(env, "dev.fallstar.standalone.NativeBootstrap");
    CHECK(name);
    jclass bootstrap = JN->CallObjectMethod(env, loader, load_class, name);
    CHECK(bootstrap);
    stage = "ClassLoader: retain NativeBootstrap.start(Activity)";
    jmethodID start = JN->GetStaticMethodID(env, bootstrap, "start", "(Landroid/app/Activity;)V");
    CHECK(start);
    jclass retained = JN->NewGlobalRef(env, bootstrap);
    CHECK(retained);
    bootstrap_class = retained;
    bootstrap_start = start;
    log_message(env, JNI_FALSE, "ClassLoader loaded NativeBootstrap");
    return JNI_TRUE;

failure:
    if (JN->ExceptionCheck(env)) JN->ExceptionDescribe(env);
    log_message(env, JNI_TRUE, stage);
    return JNI_FALSE;
}

static jboolean start_plugin(JNIEnv *env, jobject activity) {
    if (bootstrap_class == NULL) {
        jclass context = JN->FindClass(env, "android/content/Context");
        if (context == NULL) {
            JN->ExceptionDescribe(env);
            log_message(env, JNI_TRUE, "native_onCreate: Android Context class lookup failed");
            return JNI_FALSE;
        }
        jstring plugin = copy_plugin(env, activity, context);
        if (plugin == NULL || !load_plugin(env, activity, context, plugin)) return JNI_FALSE;
    } else {
        log_message(env, JNI_FALSE, "ClassLoader reused NativeBootstrap");
    }

    JN->CallStaticVoidMethod(env, bootstrap_class, bootstrap_start, activity);
    if (!JN->ExceptionCheck(env)) return JNI_TRUE;
    JN->ExceptionDescribe(env);
    log_message(env, JNI_TRUE, "plugin start: NativeBootstrap.start(Activity) failed");
    return JNI_FALSE;
}

JNIEXPORT void ANativeActivity_onCreate(ANativeActivity *activity, void *saved_state, size_t saved_size) {
    (void) saved_state;
    (void) saved_size;
    JNIEnv *env = activity->env;
    log_message(env, JNI_FALSE, "native_onCreate");
    if (JN->PushLocalFrame(env, 64) < 0) {
        JN->ExceptionDescribe(env);
        return;
    }
    if (!start_plugin(env, activity->clazz)) show_bootstrap_error(env, activity->clazz);
    JN->PopLocalFrame(env, NULL);
}
