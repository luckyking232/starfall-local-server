package dev.fallstar.offline.bridge.tests;

import dev.fallstar.offline.bridge.LaunchPlan;

public final class LaunchPlanTest {
    public static void run() {
        Assert.equals(LaunchPlan.Action.NONE, LaunchPlan.forIntent(false, null), "无自动参数不动作");
        Assert.equals(LaunchPlan.Action.NONE, LaunchPlan.forIntent(false, "unknown"), "未知模式不动作");
        Assert.equals(LaunchPlan.Action.GAME, LaunchPlan.forIntent(false, "game"), "明确游戏模式启动游戏");
        Assert.equals(LaunchPlan.Action.NONE, LaunchPlan.forIntent(false, "GAME"), "模式名大小写敏感");
        Assert.equals(LaunchPlan.Action.SELFTEST, LaunchPlan.forIntent(true, null), "自检模式启动自检");
        Assert.equals(LaunchPlan.Action.SELFTEST, LaunchPlan.forIntent(true, "game"), "自检优先且不启动游戏");
        Assert.equals("cn.haoplay.game.and.elpis", LaunchPlan.GAME_PACKAGE, "仅启动官方游戏包名");
        Assert.equals("com.pn.sdk.activitys.PnAppStartUpActivity", LaunchPlan.GAME_LAUNCHER_ACTIVITY, "原客户端启动组件");
    }
}
