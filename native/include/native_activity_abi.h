/* SPDX-License-Identifier: Apache-2.0
 * Based on the public Android NDK android/native_activity.h, Copyright
 * (C) 2010 The Android Open Source Project. Structures unused here are
 * forward-declared, so this probe needs no native SDK libraries.
 */
#ifndef STARFALL_NATIVE_ACTIVITY_ABI_H
#define STARFALL_NATIVE_ACTIVITY_ABI_H

#include <jni.h>
#include <stddef.h>
#include <stdint.h>

struct ANativeActivityCallbacks;
typedef struct AAssetManager AAssetManager;

typedef struct ANativeActivity {
    struct ANativeActivityCallbacks *callbacks;
    JavaVM *vm;
    JNIEnv *env;
    jobject clazz;
    const char *internalDataPath;
    const char *externalDataPath;
    int32_t sdkVersion;
    void *instance;
    AAssetManager *assetManager;
    const char *obbPath;
} ANativeActivity;

typedef void ANativeActivity_createFunc(ANativeActivity *, void *, size_t);
extern ANativeActivity_createFunc ANativeActivity_onCreate;

#endif
