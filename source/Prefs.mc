import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// Persistent records, adventure progress and options (Application.Storage).
// Also read by the glance, hence (:glance).
// The adventure (12 levels with a story, scrap and upgrades) replaced a 10-level campaign that was saved
// under "campaign*" keys: it starts again from the prologue with its own "adv*" keys.
(:glance)
module Prefs {
    const KEY_BEST_SCORE = "bestScore";
    const KEY_BEST_WAVE = "bestWave";
    const KEY_CAMPAIGN_LEVEL = "advLevel";
    const KEY_CAMPAIGN_BEST = "advBest";
    const KEY_CAMPAIGN_DONE = "advDone";
    const KEY_TOILET_BEST = "toiletBest";  // Toilet mode: its own records
    const KEY_TOILET_WAVE = "toiletWave";
    const KEY_SCRAP = "advScrap";
    const KEY_UPGRADES = "advUpg";
    const KEY_STORY = "advStory";          // last level whose story was told
    const KEY_MANUAL = "manualControl";
    const KEY_VIBRATION = "vibration";
    const KEY_SOUND = "sound";
    // Engagement and store review requests (Review.mc): times in seconds (Time.now().value())
    const KEY_GAMES = "gamesPlayed";
    const KEY_LAUNCHES = "launches";
    const KEY_FIRST_LAUNCH = "firstLaunch";
    const KEY_REVIEW_ASKS = "reviewAsks";  // review screens shown
    const KEY_REVIEW_LAST = "reviewLast";  // last review screen shown, or last refusal from the store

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

    // The adventure is won: the next one starts from the prologue, without scrap or upgrades.
    function onCampaignWon() as Void {
        setBool(KEY_CAMPAIGN_DONE, true);
        resetCampaign();
    }

    function resetCampaign() as Void {
        setNumber(KEY_CAMPAIGN_LEVEL, 1);
        setNumber(KEY_SCRAP, 0);
        setNumber(KEY_STORY, 0);
        Application.Storage.deleteValue(KEY_UPGRADES);
    }

    // True once the adventure has gone somewhere: "New adventure" and the workshop are offered.
    function hasCampaignProgress() as Boolean {
        if (campaignLevel() > 1 || scrap() > 0) {
            return true;
        }
        var up = upgrades();
        for (var i = 0; i < up.size(); i++) {
            if (up[i] > 0) {
                return true;
            }
        }
        return false;
    }

    // ---- Adventure scrap, upgrades and story ----

    function scrap() as Number {
        return getNumber(KEY_SCRAP, 0);
    }

    function setScrap(n as Number) as Void {
        setNumber(KEY_SCRAP, n < 0 ? 0 : n);
    }

    // Level of each weapon upgrade (Adventure.UP_*).
    function upgrades() as Array<Number> {
        var out = [0, 0, 0, 0, 0] as Array<Number>;
        var v = Application.Storage.getValue(KEY_UPGRADES);
        if (v instanceof Array) {
            var a = v as Array;
            for (var i = 0; i < out.size() && i < a.size(); i++) {
                if (a[i] instanceof Number) {
                    out[i] = a[i] as Number;
                }
            }
        }
        return out;
    }

    function setUpgrades(levels as Array<Number>) as Void {
        Application.Storage.setValue(KEY_UPGRADES, levels as Array<Application.Storage.ValueType>);
    }

    function storyTold() as Number {
        return getNumber(KEY_STORY, 0);
    }

    function setStoryTold(level as Number) as Void {
        if (level > storyTold()) {
            setNumber(KEY_STORY, level);
        }
    }

    // ---- Engagement and review requests ----

    function gamesPlayed() as Number {
        return getNumber(KEY_GAMES, 0);
    }

    function addGamePlayed() as Void {
        setNumber(KEY_GAMES, gamesPlayed() + 1);
    }

    function launches() as Number {
        return getNumber(KEY_LAUNCHES, 0);
    }

    function firstLaunch() as Number {
        return getNumber(KEY_FIRST_LAUNCH, 0);
    }

    // Called when the game itself starts (not the glance). The first one is dated.
    function addLaunch(now as Number) as Void {
        setNumber(KEY_LAUNCHES, launches() + 1);
        if (firstLaunch() <= 0) {
            setNumber(KEY_FIRST_LAUNCH, now);
        }
    }

    function reviewAsks() as Number {
        return getNumber(KEY_REVIEW_ASKS, 0);
    }

    function reviewLast() as Number {
        return getNumber(KEY_REVIEW_LAST, 0);
    }

    function onReviewShown(now as Number) as Void {
        setNumber(KEY_REVIEW_ASKS, reviewAsks() + 1);
        setNumber(KEY_REVIEW_LAST, now);
    }

    // The store refused (the player does not meet its requirements, e.g. already reviewed): wait as
    // long as after a review screen before asking again.
    function onReviewDenied(now as Number) as Void {
        setNumber(KEY_REVIEW_LAST, now);
    }

    // ---- Records ----

    // Survival, the adventure and Toilet mode each keep their best score; Survival and Toilet mode their
    // best wave.
    function bestScore(mode as Number) as Number {
        return getNumber(bestKey(mode), 0);
    }

    function bestWave(mode as Number) as Number {
        return getNumber(waveKey(mode), 0);
    }

    // Storage keys of a mode's records (Config.MODE_*).
    function bestKey(mode as Number) as String {
        if (mode == Config.MODE_CAMPAIGN) {
            return KEY_CAMPAIGN_BEST;
        }
        return mode == Config.MODE_TOILET ? KEY_TOILET_BEST : KEY_BEST_SCORE;
    }

    function waveKey(mode as Number) as String {
        return mode == Config.MODE_TOILET ? KEY_TOILET_WAVE : KEY_BEST_WAVE;
    }

    // Saves the result of a finished game (by the game, never in the glance). Returns true for a new
    // best score.
    (:typecheck(disableGlanceCheck))
    function recordResult(model as GameModel) as Boolean {
        var isRecord = false;
        var key = bestKey(model.mode);
        if (model.score > getNumber(key, 0)) {
            setNumber(key, model.score);
            isRecord = model.score > 0;
        }
        if (!model.isCampaign() && model.wave > bestWave(model.mode)) {
            setNumber(waveKey(model.mode), model.wave);
        }
        return isRecord;
    }
}
