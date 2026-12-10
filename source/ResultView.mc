import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// End of game screen: game over or campaign victory.
class ResultView extends WatchUi.View {
    private var _victory as Boolean;
    private var _campaign as Boolean;
    private var _toilet as Boolean;
    private var _score as Number;
    private var _wave as Number;
    private var _kills as Number;
    private var _scrap as Number;
    private var _best as Number;
    private var _newRecord as Boolean;

    function initialize(model as GameModel, newRecord as Boolean) {
        View.initialize();
        _victory = model.state == Config.STATE_VICTORY;
        _campaign = model.isCampaign();
        _toilet = model.isSeated();
        _score = model.score;
        _wave = model.wave;
        _kills = model.kills;
        _scrap = model.scrapEarned;
        _best = Prefs.bestScore(model.mode);
        _newRecord = newRecord;
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

        dc.setColor(Theme.RESULT_BG, Theme.RESULT_BG);
        dc.clear();

        // Title
        // On round screens the circle is about 0.78 of the width that high up.
        var title = Nav.str(_victory ? Rez.Strings.Victory : Rez.Strings.GameOver);
        dc.setColor(_victory ? Theme.RESULT_VICTORY : Theme.RESULT_GAME_OVER, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.19, TextFit.font(dc, title, Graphics.FONT_MEDIUM, w * 0.76), title, just);

        // Mode and wave / level reached
        var modeLine = _campaign
            ? Nav.str(Rez.Strings.Campaign) + " - " + Nav.str(Rez.Strings.LevelPrefix) + " " + _wave.toString()
            : Nav.str(_toilet ? Rez.Strings.Toilet : Rez.Strings.Survival) + " - " + Nav.str(Rez.Strings.WavePrefix)
                + " " + _wave.toString();
        dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.31, Graphics.FONT_XTINY, modeLine, just);

        // Score
        dc.setColor(0xFFFFFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.45, Graphics.FONT_NUMBER_MEDIUM, _score.toString(), just);

        // Record
        if (_newRecord) {
            dc.setColor(0xFFFF00, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, h * 0.59, Graphics.FONT_TINY, Nav.str(Rez.Strings.NewRecord), just);
        } else {
            dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, h * 0.59, Graphics.FONT_TINY,
                Nav.str(Rez.Strings.BestPrefix) + " " + _best.toString(), just);
        }

        // Kills, and the scrap earned in the adventure (on two lines when one is too narrow)
        var kills = Nav.str(Rez.Strings.KillsPrefix) + " " + _kills.toString();
        dc.setColor(Theme.RESULT_KILLS, Graphics.COLOR_TRANSPARENT);
        if (_campaign) {
            var scrap = Nav.str(Rez.Strings.ScrapPrefix) + " +" + _scrap.toString();
            var both = kills + "   " + scrap;
            if (dc.getTextWidthInPixels(both, Graphics.FONT_XTINY) <= w * 0.84) {
                dc.drawText(cx, h * 0.68, Graphics.FONT_XTINY, both, just);
            } else {
                dc.drawText(cx, h * 0.655, Graphics.FONT_XTINY, kills, just);
                dc.setColor(Theme.SCRAP, Graphics.COLOR_TRANSPARENT);
                dc.drawText(cx, h * 0.715, Graphics.FONT_XTINY, scrap, just);
            }
        } else {
            dc.drawText(cx, h * 0.68, Graphics.FONT_XTINY, kills, just);
        }

        // Hints
        var replay = (_campaign && !_victory) ? Rez.Strings.Continue : Rez.Strings.Replay;
        dc.setColor(0xFFFFFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.79, Graphics.FONT_XTINY, Nav.str(replay), just);
        dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.87, Graphics.FONT_XTINY, Nav.str(Rez.Strings.BackToMenu), just);
    }
}

class ResultDelegate extends WatchUi.BehaviorDelegate {
    private var _mode as Number;
    private var _review as ReviewRequest or Null;

    // `review`: a store review requested after a good moment (GameView.showResultScreen), or null.
    function initialize(mode as Number, review as ReviewRequest or Null) {
        BehaviorDelegate.initialize();
        _mode = mode;
        _review = review;
    }

    // START also as a key: on some touch watches the button does not raise onSelect.
    function onKey(keyEvent as WatchUi.KeyEvent) as Boolean {
        if (keyEvent.getKey() == WatchUi.KEY_ENTER) {
            _restart();
            return true;
        }
        return BehaviorDelegate.onKey(keyEvent);
    }

    function onSelect() as Boolean {
        _restart();
        return true;
    }

    function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        _restart();
        return true;
    }

    function onBack() as Boolean {
        if (!_reviewFirst()) {
            Nav.switchToMainMenu();
        }
        return true;
    }

    private function _restart() as Void {
        if (_reviewFirst()) {
            return;
        }
        if (_mode == Config.MODE_CAMPAIGN) {
            Nav.startCampaign();
        } else {
            Nav.startGame(_mode, 1);    // Survival or Toilet mode: the same mode again
        }
    }

    // The first action after a good moment opens the store's review screen, once, when the store has
    // granted it. The player comes back to this screen afterwards, and the next action works as usual.
    // Returns true when the review screen was opened.
    private function _reviewFirst() as Boolean {
        var review = _review;
        if (review == null || !review.ready()) {
            return false;
        }
        _review = null;
        return review.start();
    }
}
