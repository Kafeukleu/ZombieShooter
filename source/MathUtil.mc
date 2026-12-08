import Toybox.Lang;
import Toybox.Math;

// Small math helpers. All angles are in degrees unless stated otherwise.
module MathUtil {
    const DEG_TO_RAD = 0.017453292;
    const RAD_TO_DEG = 57.29578;

    // Wraps an angle to ]-180, 180].
    function wrapDeg(a as Numeric) as Float {
        var x = a.toFloat();
        if (x > 180.0 || x <= -180.0) {
            x = x - 360.0 * Math.floor((x + 180.0) / 360.0).toFloat();
            if (x <= -180.0) {
                x += 360.0;
            }
            if (x > 180.0) {
                x -= 360.0;
            }
        }
        return x;
    }

    // Normalizes an angle to [0, 360[.
    function norm360(a as Numeric) as Float {
        var x = a.toFloat();
        if (x >= 360.0 || x < 0.0) {
            x = x - 360.0 * Math.floor(x / 360.0).toFloat();
            if (x >= 360.0) {
                x -= 360.0;
            }
            if (x < 0.0) {
                x += 360.0;
            }
        }
        return x;
    }

    function absF(x as Float) as Float {
        return x < 0.0 ? -x : x;
    }

    function clampF(v as Float, lo as Float, hi as Float) as Float {
        if (v < lo) {
            return lo;
        }
        if (v > hi) {
            return hi;
        }
        return v;
    }

    function minN(a as Number, b as Number) as Number {
        return a < b ? a : b;
    }

    function maxN(a as Number, b as Number) as Number {
        return a > b ? a : b;
    }

    function lerp(a as Float, b as Float, t as Float) as Float {
        return a + (b - a) * t;
    }

    function sinDeg(a as Float) as Float {
        return Math.sin(a * DEG_TO_RAD).toFloat();
    }

    function cosDeg(a as Float) as Float {
        return Math.cos(a * DEG_TO_RAD).toFloat();
    }

    // Angular half width (degrees) of an object of the given half width seen at the given distance.
    function angularHalfWidth(halfWidth as Float, dist as Float) as Float {
        var d = dist < 0.1 ? 0.1 : dist;
        return Math.atan2(halfWidth, d).toFloat() * RAD_TO_DEG;
    }

    // Random float in [0, 1[.
    function rand01() as Float {
        return (Math.rand() % 10000).toFloat() / 10000.0;
    }

    // Random float in [lo, hi[.
    function randRange(lo as Float, hi as Float) as Float {
        return lo + (hi - lo) * rand01();
    }

    // Random integer in [0, n[.
    function randInt(n as Number) as Number {
        if (n <= 0) {
            return 0;
        }
        return Math.rand() % n;
    }
}
