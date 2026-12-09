import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Glance (the list of glances, next to the watch face): the game name, the Survival best score and
// the Campaign level the player continues from. Runs in the glance process: only (:glance) code and
// resources with scope="glance" are available there.
(:glance)
class ZombieGlanceView extends WatchUi.GlanceView {
    const COL_TITLE = Theme.GLANCE_TITLE;   // the title screen's colour
    const COL_LABEL = 0xAAAAAA;
    const COL_VALUE = 0xFFFFFF;

    // Each row lists its labels from the longest to the shortest: the glance is only 140 px wide on a
    // Forerunner 255S, and the Venu Sq 2 uses large fonts.
    private var _titles as Array<String>;
    private var _bestLabels as Array<String>;
    private var _campaignLabels as Array<String>;

    function initialize() {
        GlanceView.initialize();
        var title = (WatchUi.loadResource(Rez.Strings.AppName) as String).toUpper();
        var chars = title.toCharArray();
        var lastSpace = -1;
        for (var i = 0; i < chars.size(); i++) {
            if (chars[i] == ' ') {
                lastSpace = i;
            }
        }
        // "ZOMBIE SHOOTER FPS", then "ZOMBIE SHOOTER"
        _titles = lastSpace > 0 ? [title, title.substring(0, lastSpace) as String] : [title];
        _bestLabels = [_str(Rez.Strings.GlanceBest), _str(Rez.Strings.Survival)];
        // The progress text alone ("Level 3/10") still reads as the campaign one.
        _campaignLabels = [_str(Rez.Strings.Campaign), ""];
    }

    function onUpdate(dc as Dc) as Void {
        // Read on every update: some watches keep the glance alive while the game is played.
        var best = Prefs.bestScore(Config.MODE_SURVIVAL).toString();
        var campaign = Prefs.campaignProgressText();

        var rowH = dc.getHeight() / 3.0;
        _drawRow(dc, rowH * 0.5, _titles, COL_TITLE, null);
        _drawRow(dc, rowH * 1.5, _bestLabels, COL_LABEL, best);
        _drawRow(dc, rowH * 2.5, _campaignLabels, COL_LABEL, campaign);
    }

    // Left aligned "label value": the first label that fits the glance width, in the glance font,
    // else in the smallest font. The last label is used when none fits.
    private function _drawRow(dc as Dc, y as Float, labels as Array<String>, labelColor as Number,
            value as String or Null) as Void {
        var fonts = [Graphics.FONT_GLANCE, Graphics.FONT_XTINY] as Array<Graphics.FontType>;
        var label = labels[labels.size() - 1];
        var font = Graphics.FONT_XTINY;
        var found = false;
        for (var i = 0; i < labels.size() && !found; i++) {
            for (var f = 0; f < fonts.size() && !found; f++) {
                if (dc.getTextWidthInPixels(_join(labels[i], value), fonts[f]) <= dc.getWidth()) {
                    label = labels[i];
                    font = fonts[f];
                    found = true;
                }
            }
        }

        var just = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        var x = 0;
        if (!label.equals("")) {
            dc.setColor(labelColor, Graphics.COLOR_TRANSPARENT);
            dc.drawText(0, y, font, label, just);
            x = dc.getTextWidthInPixels(label + " ", font);
        }
        if (value != null) {
            dc.setColor(COL_VALUE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y, font, value, just);
        }
    }

    private function _join(label as String, value as String or Null) as String {
        if (value == null) {
            return label;
        }
        return label.equals("") ? value : label + " " + value;
    }

    private function _str(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }
}
