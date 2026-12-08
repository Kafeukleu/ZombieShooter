import Toybox.Lang;
import Toybox.Sensor;

// Provides the player's heading in degrees [0, 360[ (0 = north, clockwise).
// Reads the watch compass, smooths it, and falls back to a manual mode (buttons / swipes)
// when the compass is disabled in the options or does not answer.
class HeadingProvider {
    var heading as Float = 0.0;
    var manual as Boolean = false;
    var compassLost as Boolean = false;     // true when the manual mode was forced by a missing compass

    private var _hasReading as Boolean = false;
    private var _noReadingTime as Float = 0.0;
    private var _frame as Number = 0;
    private var _listening as Boolean = false;

    function initialize(forceManual as Boolean) {
        manual = forceManual;
    }

    function start() as Void {
        if (manual || _listening) {
            return;
        }
        // Keeps the sensor pipeline awake; the heading itself is polled every frame.
        Sensor.enableSensorEvents(method(:onSensor));
        _listening = true;
    }

    function stop() as Void {
        if (_listening) {
            Sensor.enableSensorEvents(null);
            _listening = false;
        }
    }

    function onSensor(info as Sensor.Info) as Void {
        // Nothing to do: the polling in update() reads the freshest value.
    }

    function update(dt as Float) as Void {
        if (manual) {
            return;
        }
        _frame += 1;
        if (_frame % Config.HEADING_POLL_EVERY != 0) {
            return;
        }
        var raw = _readRadians();
        if (raw != null) {
            applyReading(raw * MathUtil.RAD_TO_DEG);
            _noReadingTime = 0.0;
        } else {
            _noReadingTime += dt * Config.HEADING_POLL_EVERY;
            if (_noReadingTime >= Config.COMPASS_TIMEOUT) {
                manual = true;
                compassLost = true;
                stop();
            }
        }
    }

    // Feeds a compass reading (degrees). Exponential smoothing on the shortest arc,
    // so that 359 deg -> 1 deg does not spin the view the long way round.
    function applyReading(deg as Float) as Void {
        if (!_hasReading) {
            heading = MathUtil.norm360(deg);
            _hasReading = true;
            return;
        }
        var delta = MathUtil.wrapDeg(deg - heading);
        heading = MathUtil.norm360(heading + delta * Config.HEADING_SMOOTHING);
    }

    // Manual rotation (positive = turn right).
    function rotate(deltaDeg as Float) as Void {
        heading = MathUtil.norm360(heading + deltaDeg);
    }

    private function _readRadians() as Float or Null {
        var info = Sensor.getInfo();
        if (info has :heading) {
            var h = info.heading;
            if (h != null) {
                return h.toFloat();
            }
        }
        return null;
    }
}
