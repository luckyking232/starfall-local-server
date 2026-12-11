.class public Lstarfall/OfflineStartActivity;
.super Landroid/app/Activity;
.source "OfflineStartActivity.java"

.method public constructor <init>()V
    .locals 0
    invoke-direct {p0}, Landroid/app/Activity;-><init>()V
    return-void
.end method

.method protected onCreate(Landroid/os/Bundle;)V
    .locals 2
    invoke-super {p0, p1}, Landroid/app/Activity;->onCreate(Landroid/os/Bundle;)V
    new-instance v0, Landroid/content/Intent;
    const-class v1, Lcom/unity3d/player/UnityPlayerActivity;
    invoke-direct {v0, p0, v1}, Landroid/content/Intent;-><init>(Landroid/content/Context;Ljava/lang/Class;)V
    invoke-virtual {p0, v0}, Lstarfall/OfflineStartActivity;->startActivity(Landroid/content/Intent;)V
    invoke-virtual {p0}, Lstarfall/OfflineStartActivity;->finish()V
    return-void
.end method
