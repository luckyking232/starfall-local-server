.class public Lstarfall/OfflineComponentFactory;
.super Landroidx/core/app/CoreComponentFactory;
.source "OfflineComponentFactory.java"

.field private static final PATCH_FLAGS:I = @PATCH_FLAGS@
.field private static final DIRECT_START:Z = @DIRECT_START@
.field private static nativeLibraryLoaded:Z

.method public constructor <init>()V
    .locals 2
    invoke-direct {p0}, Landroidx/core/app/CoreComponentFactory;-><init>()V
    const-string v0, "StarfallOffline"
    const-string v1, "component factory loaded"
    invoke-static {v0, v1}, Landroid/util/Log;->i(Ljava/lang/String;Ljava/lang/String;)I
    return-void
.end method

.method private static native nativeInstall(JI)I
.end method

.method public static findLibraryBase(Ljava/lang/String;)J
    .locals 12
    const-wide/16 v0, 0x0
    const-wide/16 v2, 0x0
    :try_start
    new-instance v4, Ljava/io/BufferedReader;
    new-instance v5, Ljava/io/FileReader;
    const-string v6, "/proc/self/maps"
    invoke-direct {v5, v6}, Ljava/io/FileReader;-><init>(Ljava/lang/String;)V
    invoke-direct {v4, v5}, Ljava/io/BufferedReader;-><init>(Ljava/io/Reader;)V
    :loop
    invoke-virtual {v4}, Ljava/io/BufferedReader;->readLine()Ljava/lang/String;
    move-result-object v5
    if-eqz v5, :done
    invoke-virtual {v5, p0}, Ljava/lang/String;->endsWith(Ljava/lang/String;)Z
    move-result v6
    if-eqz v6, :loop
    const/16 v6, 0x2d
    invoke-virtual {v5, v6}, Ljava/lang/String;->indexOf(I)I
    move-result v6
    if-ltz v6, :loop
    const/16 v7, 0x20
    invoke-virtual {v5, v7, v6}, Ljava/lang/String;->indexOf(II)I
    move-result v7
    add-int/lit8 v7, v7, 0x1
    const/16 v8, 0x20
    invoke-virtual {v5, v8, v7}, Ljava/lang/String;->indexOf(II)I
    move-result v7
    add-int/lit8 v7, v7, 0x1
    const/16 v8, 0x20
    invoke-virtual {v5, v8, v7}, Ljava/lang/String;->indexOf(II)I
    move-result v8
    invoke-virtual {v5, v7, v8}, Ljava/lang/String;->substring(II)Ljava/lang/String;
    move-result-object v7
    const/16 v8, 0x10
    invoke-static {v7, v8}, Ljava/lang/Long;->parseLong(Ljava/lang/String;I)J
    move-result-wide v10
    const/4 v7, 0x0
    invoke-virtual {v5, v7, v6}, Ljava/lang/String;->substring(II)Ljava/lang/String;
    move-result-object v5
    invoke-static {v5, v8}, Ljava/lang/Long;->parseLong(Ljava/lang/String;I)J
    move-result-wide v8
    sub-long/2addr v8, v10
    cmp-long v5, v0, v2
    if-eqz v5, :minimum
    cmp-long v5, v8, v0
    if-gez v5, :loop
    :minimum
    move-wide v0, v8
    goto :loop
    :done
    invoke-virtual {v4}, Ljava/io/BufferedReader;->close()V
    :try_end
    .catch Ljava/io/IOException; {:try_start .. :try_end} :error
    return-wide v0
    :error
    move-exception v0
    new-instance v1, Ljava/lang/IllegalStateException;
    const-string v2, "Unable to read native library map"
    invoke-direct {v1, v2, v0}, Ljava/lang/IllegalStateException;-><init>(Ljava/lang/String;Ljava/lang/Throwable;)V
    throw v1
.end method

.method public static install(Landroid/app/Activity;Z)I
    .locals 6
    sget v0, Lstarfall/OfflineComponentFactory;->PATCH_FLAGS:I
    if-eqz v0, :not_installed
    invoke-virtual {p0}, Landroid/app/Activity;->getClass()Ljava/lang/Class;
    move-result-object v0
    invoke-virtual {v0}, Ljava/lang/Class;->getName()Ljava/lang/String;
    move-result-object v0
    const-string v1, "com.unity3d.player.UnityPlayerActivity"
    invoke-virtual {v0, v1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v0
    if-eqz v0, :not_installed
    const-string v0, "libil2cpp.so"
    invoke-static {v0}, Lstarfall/OfflineComponentFactory;->findLibraryBase(Ljava/lang/String;)J
    move-result-wide v0
    const-wide/16 v2, 0x0
    cmp-long v4, v0, v2
    if-nez v4, :mapped
    if-eqz p1, :not_installed
    new-instance v0, Ljava/lang/IllegalStateException;
    const-string v1, "libil2cpp.so is not mapped"
    invoke-direct {v0, v1}, Ljava/lang/IllegalStateException;-><init>(Ljava/lang/String;)V
    throw v0
    :mapped
    sget-boolean v2, Lstarfall/OfflineComponentFactory;->nativeLibraryLoaded:Z
    if-nez v2, :patch
    const-string v2, "offline"
    invoke-static {v2}, Ljava/lang/System;->loadLibrary(Ljava/lang/String;)V
    const/4 v2, 0x1
    sput-boolean v2, Lstarfall/OfflineComponentFactory;->nativeLibraryLoaded:Z
    :patch
    sget v2, Lstarfall/OfflineComponentFactory;->PATCH_FLAGS:I
    invoke-static {v0, v1, v2}, Lstarfall/OfflineComponentFactory;->nativeInstall(JI)I
    move-result v2
    if-eqz v2, :failure
    const-string v0, "StarfallOffline"
    const-string v1, "native install succeeded"
    invoke-static {v0, v1}, Landroid/util/Log;->i(Ljava/lang/String;Ljava/lang/String;)I
    const/4 v0, 0x1
    return v0
    :failure
    new-instance v0, Ljava/lang/IllegalStateException;
    new-instance v1, Ljava/lang/StringBuilder;
    move v3, v2
    const-string v2, "Native install failed: "
    invoke-direct {v1, v2}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V
    invoke-virtual {v1, v3}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;
    move-result-object v1
    invoke-virtual {v1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;
    move-result-object v1
    invoke-direct {v0, v1}, Ljava/lang/IllegalStateException;-><init>(Ljava/lang/String;)V
    throw v0
    :not_installed
    const/4 v0, 0x0
    return v0
.end method

.method public instantiateApplication(Ljava/lang/ClassLoader;Ljava/lang/String;)Landroid/app/Application;
    .locals 1
    invoke-super {p0, p1, p2}, Landroidx/core/app/CoreComponentFactory;->instantiateApplication(Ljava/lang/ClassLoader;Ljava/lang/String;)Landroid/app/Application;
    move-result-object p1
    sget v0, Lstarfall/OfflineComponentFactory;->PATCH_FLAGS:I
    if-eqz v0, :return
    new-instance v0, Lstarfall/OfflineLifecycleCallbacks;
    invoke-direct {v0}, Lstarfall/OfflineLifecycleCallbacks;-><init>()V
    invoke-virtual {p1, v0}, Landroid/app/Application;->registerActivityLifecycleCallbacks(Landroid/app/Application$ActivityLifecycleCallbacks;)V
    :return
    return-object p1
.end method

.method public instantiateActivity(Ljava/lang/ClassLoader;Ljava/lang/String;Landroid/content/Intent;)Landroid/app/Activity;
    .locals 1
    sget-boolean v0, Lstarfall/OfflineComponentFactory;->DIRECT_START:Z
    if-eqz v0, :original
    const-string v0, "com.pn.sdk.activitys.PnAppStartUpActivity"
    invoke-virtual {v0, p2}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v0
    if-eqz v0, :original
    new-instance v0, Lstarfall/OfflineStartActivity;
    invoke-direct {v0}, Lstarfall/OfflineStartActivity;-><init>()V
    return-object v0
    :original
    invoke-super {p0, p1, p2, p3}, Landroidx/core/app/CoreComponentFactory;->instantiateActivity(Ljava/lang/ClassLoader;Ljava/lang/String;Landroid/content/Intent;)Landroid/app/Activity;
    move-result-object p1
    return-object p1
.end method
