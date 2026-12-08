import Toybox.Lang;

// Decides which zombies appear in a wave and when.
// Survival: endless waves computed from formulas. Campaign: fixed table of levels.
class WaveDirector {
    var speedMul as Float = 1.0;
    var spawnInterval as Float = 2.5;
    var maxAlive as Number = 3;
    var total as Number = 0;          // zombies in this wave
    var spawned as Number = 0;

    private var _queue as Array<Number> = [] as Array<Number>;
    private var _timer as Float = 0.0;

    function initialize() {
    }

    // ---- Survival formulas (wave numbers start at 1) ----

    static function survivalCount(wave as Number) as Number {
        return MathUtil.minN(4 + 2 * wave, 40);
    }

    static function survivalRunnerChance(wave as Number) as Float {
        if (wave < 3) {
            return 0.0;
        }
        return MathUtil.clampF(0.1 * (wave - 2), 0.0, 0.4);
    }

    static function survivalBruteChance(wave as Number) as Float {
        if (wave < 5) {
            return 0.0;
        }
        return MathUtil.clampF(0.05 * (wave - 4), 0.0, 0.25);
    }

    static function survivalSpeedMul(wave as Number) as Float {
        return MathUtil.clampF(1.0 + 0.06 * (wave - 1), 1.0, 1.8);
    }

    static function survivalInterval(wave as Number) as Float {
        return MathUtil.clampF(2.6 - 0.15 * (wave - 1), 0.6, 2.6);
    }

    static function survivalMaxAlive(wave as Number) as Number {
        return MathUtil.minN(2 + (wave + 1) / 2, 10);
    }

    // ---- Campaign table ----
    // Each level: [walkers, runners, brutes, bosses, speed %, spawn interval ms, max alive]
    static function campaignLevel(level as Number) as Array<Number> {
        var table = [
            [5, 0, 0, 0, 90, 3000, 2],
            [7, 0, 0, 0, 100, 2600, 3],
            [6, 3, 0, 0, 100, 2400, 3],
            [8, 4, 0, 0, 105, 2200, 4],
            [6, 3, 2, 0, 105, 2200, 4],
            [8, 5, 2, 0, 110, 2000, 5],
            [8, 6, 3, 0, 115, 1800, 5],
            [10, 6, 4, 0, 120, 1600, 6],
            [12, 8, 5, 0, 125, 1500, 6],
            [8, 6, 3, 1, 125, 1500, 6]
        ] as Array<Array<Number>>;
        var i = level - 1;
        if (i < 0) {
            i = 0;
        }
        if (i >= table.size()) {
            i = table.size() - 1;
        }
        return table[i];
    }

    // ---- Setup ----

    function setupSurvival(wave as Number) as Void {
        speedMul = WaveDirector.survivalSpeedMul(wave);
        spawnInterval = WaveDirector.survivalInterval(wave);
        maxAlive = WaveDirector.survivalMaxAlive(wave);
        total = WaveDirector.survivalCount(wave);
        var runnerChance = WaveDirector.survivalRunnerChance(wave);
        var bruteChance = WaveDirector.survivalBruteChance(wave);
        _queue = [] as Array<Number>;
        for (var i = 0; i < total; i++) {
            var r = MathUtil.rand01();
            var kind = ZombieKind.WALKER;
            // The first zombies of a wave are always walkers to ease the start.
            if (i >= 2) {
                if (r < bruteChance) {
                    kind = ZombieKind.BRUTE;
                } else if (r < bruteChance + runnerChance) {
                    kind = ZombieKind.RUNNER;
                }
            }
            _queue.add(kind);
        }
        _reset();
    }

    function setupCampaign(level as Number) as Void {
        var row = WaveDirector.campaignLevel(level);
        speedMul = row[4].toFloat() / 100.0;
        spawnInterval = row[5].toFloat() / 1000.0;
        maxAlive = row[6];
        _queue = [] as Array<Number>;
        var kinds = [ZombieKind.WALKER, ZombieKind.RUNNER, ZombieKind.BRUTE] as Array<Number>;
        for (var c = 0; c < kinds.size(); c++) {
            for (var n = 0; n < row[c]; n++) {
                _queue.add(kinds[c]);
            }
        }
        _shuffle(_queue);
        // Make sure the level opens with a walker when there is one.
        for (var w = 0; w < _queue.size(); w++) {
            if (_queue[w] == ZombieKind.WALKER) {
                var tmp = _queue[0];
                _queue[0] = _queue[w];
                _queue[w] = tmp;
                break;
            }
        }
        // Bosses come last.
        for (var b = 0; b < row[3]; b++) {
            _queue.add(ZombieKind.BOSS);
        }
        total = _queue.size();
        _reset();
    }

    // ---- Runtime ----

    // Returns the kind of zombie to spawn now, or -1.
    function update(dt as Float, alive as Number) as Number {
        if (_queue.size() == 0) {
            return -1;
        }
        _timer -= dt;
        if (_timer > 0.0 || alive >= maxAlive) {
            return -1;
        }
        var kind = _queue[0];
        _queue = _queue.slice(1, null) as Array<Number>;
        spawned += 1;
        // Next spawn: interval +/- 30 %, a boss gets some room.
        _timer = spawnInterval * MathUtil.randRange(0.7, 1.3);
        if (kind == ZombieKind.BOSS) {
            _timer += 2.0;
        }
        return kind;
    }

    function isDone() as Boolean {
        return _queue.size() == 0;
    }

    function remaining() as Number {
        return _queue.size();
    }

    function hasBoss() as Boolean {
        for (var i = 0; i < _queue.size(); i++) {
            if (_queue[i] == ZombieKind.BOSS) {
                return true;
            }
        }
        return false;
    }

    private function _reset() as Void {
        spawned = 0;
        _timer = 0.6;
    }

    private function _shuffle(a as Array<Number>) as Void {
        for (var i = a.size() - 1; i > 0; i--) {
            var j = MathUtil.randInt(i + 1);
            var tmp = a[i];
            a[i] = a[j];
            a[j] = tmp;
        }
    }
}
