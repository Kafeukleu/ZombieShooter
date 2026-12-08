import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// Persistent records, campaign progress and options (Application.Storage).
// Also read by the glance, hence (:glance).
(:glance)
module Prefs {
    const KEY_BEST_SCORE = "bestScore";
    const KEY_BEST_WAVE = "bestWave";
    const KEY_CAMPAIGN_LEVEL = "campaignLevel";
    const KEY_CAMPAIGN_BEST = "campaignBest";
    const KEY_CAMPAIGN_DONE = "campaignDone";
    const KEY_MANUAL = "manualControl";
    const KEY_VIBRATION = "vibration";
    const KEY_SOUND = "sound";

    function getNumber(key as String, def as Number) as Number {
        var v = Application.Storage.getValue(key);
        if (v instanceof Number) {
            return v as Number;
        }
        return def;
    }

    function getBool(key as String, def as Boolean) as Boolean {
        var v = Application.Storage.getValue(key);
        if (v instanceof Boolean) {
            return v as Boolean;
        }
        return def;
    }

    function setNumber(key as String, value as Number) as Void {
        Application.Storage.setValue(key, value);
    }

    function setBool(key as String, value as Boolean) as Void {
        Application.Storage.setValue(key, value);
    }

    // ---- Options ----

    function manualControl() as Boolean {
        return getBool(KEY_MANUAL, false);
    }

    function vibration() as Boolean {
        return getBool(KEY_VIBRATION, true);
    }

    function sound() as Boolean {
        return getBool(KEY_SOUND, true);
    }

    // ---- Campaign progress ----

    // Level the campaign continues from (1..CAMPAIGN_LEVELS).
    function campaignLevel() as Number {
        var lvl = getNumber(KEY_CAMPAIGN_LEVEL, 1);
        if (lvl < 1) {
            return 1;
        }
        if (lvl > Config.CAMPAIGN_LEVELS) {
            return Config.CAMPAIGN_LEVELS;
        }
        return lvl;
    }

    function campaignDone() as Boolean {
        return getBool(KEY_CAMPAIGN_DONE, false);
    }

    // Progress shown by the main menu and the glance: "Level 3/10", or "Completed" once the campaign
    // has been won and not restarted.
    function campaignProgressText() as String {
        var level = campaignLevel();
        if (campaignDone() && level == 1) {
            return WatchUi.loadResource(Rez.Strings.Completed) as String;
        }
        return (WatchUi.loadResource(Rez.Strings.LevelPrefix) as String) + " " + level.toString() + "/"
            + Config.CAMPAIGN_LEVELS.toString();
    }

    // Called when a campaign level is cleared (by the game, never in the glance).
    (:typecheck(disableGlanceCheck))
    function onCampaignLevelCleared(level as Number) as Void {
        var next = MathUtil.minN(level + 1, Config.CAMPAIGN_LEVELS);
        if (next > campaignLevel()) {
            setNumber(KEY_CAMPAIGN_LEVEL, next);
        }
    }

    function onCampaignWon() as Void {
        setBool(KEY_CAMPAIGN_DONE, true);
        setNumber(KEY_CAMPAIGN_LEVEL, 1);
    }

    function resetCampaign() as Void {
        setNumber(KEY_CAMPAIGN_LEVEL, 1);
    }

    // ---- Records ----

    function bestScore(mode as Number) as Number {
        return getNumber(mode == Config.MODE_CAMPAIGN ? KEY_CAMPAIGN_BEST : KEY_BEST_SCORE, 0);
    }

    function bestWave() as Number {
        return getNumber(KEY_BEST_WAVE, 0);
    }

    // Saves the result of a finished game (by the game, never in the glance). Returns true for a new
    // best score.
    (:typecheck(disableGlanceCheck))
    function recordResult(model as GameModel) as Boolean {
        var isRecord = false;
        var key = model.isCampaign() ? KEY_CAMPAIGN_BEST : KEY_BEST_SCORE;
        if (model.score > getNumber(key, 0)) {
            setNumber(key, model.score);
            isRecord = model.score > 0;
        }
        if (!model.isCampaign() && model.wave > bestWave()) {
            setNumber(KEY_BEST_WAVE, model.wave);
        }
        return isRecord;
    }
}
