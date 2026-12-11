.class public Lstarfall/OfflineLifecycleCallbacks;
.super Ljava/lang/Object;
.source "OfflineLifecycleCallbacks.java"
.implements Landroid/app/Application$ActivityLifecycleCallbacks;

.field private installed:Z

.method public constructor <init>()V
    .locals 0
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V
    return-void
.end method

.method private installIfUnity(Landroid/app/Activity;Z)V
    .locals 1
    iget-boolean v0, p0, Lstarfall/OfflineLifecycleCallbacks;->installed:Z
    if-nez v0, :return
    invoke-static {p1, p2}, Lstarfall/OfflineComponentFactory;->install(Landroid/app/Activity;Z)I
    move-result v0
    if-eqz v0, :return
    const/4 v0, 0x1
    iput-boolean v0, p0, Lstarfall/OfflineLifecycleCallbacks;->installed:Z
    :return
    return-void
.end method

.method public onActivityCreated(Landroid/app/Activity;Landroid/os/Bundle;)V
    .locals 1
    const/4 v0, 0x0
    invoke-direct {p0, p1, v0}, Lstarfall/OfflineLifecycleCallbacks;->installIfUnity(Landroid/app/Activity;Z)V
    return-void
.end method

.method public onActivityStarted(Landroid/app/Activity;)V
    .locals 0
    return-void
.end method

.method public onActivityResumed(Landroid/app/Activity;)V
    .locals 1
    const/4 v0, 0x1
    invoke-direct {p0, p1, v0}, Lstarfall/OfflineLifecycleCallbacks;->installIfUnity(Landroid/app/Activity;Z)V
    return-void
.end method

.method public onActivityPaused(Landroid/app/Activity;)V
    .locals 0
    return-void
.end method

.method public onActivityStopped(Landroid/app/Activity;)V
    .locals 0
    return-void
.end method

.method public onActivitySaveInstanceState(Landroid/app/Activity;Landroid/os/Bundle;)V
    .locals 0
    return-void
.end method

.method public onActivityDestroyed(Landroid/app/Activity;)V
    .locals 0
    return-void
.end method
