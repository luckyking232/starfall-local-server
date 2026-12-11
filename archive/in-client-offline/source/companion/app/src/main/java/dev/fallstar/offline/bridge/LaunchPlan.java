package dev.fallstar.offline.bridge;

public final class LaunchPlan {
    public static final String GAME_PACKAGE = "cn.haoplay.game.and.elpis";
    public static final String GAME_LAUNCHER_ACTIVITY = "com.pn.sdk.activitys.PnAppStartUpActivity";

    public enum Action { NONE, SELFTEST, GAME }

    private LaunchPlan() {
    }

    public static Action forIntent(boolean selfTest, String mode) {
        if (selfTest) {
            return Action.SELFTEST;
        }
        if ("game".equals(mode)) {
            return Action.GAME;
        }
        return Action.NONE;
    }
}
