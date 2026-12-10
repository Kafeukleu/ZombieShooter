import Toybox.Lang;

// Columns of a level of the adventure table (WaveDirector.campaignLevel): how many zombies of each kind
// of WaveDirector.columnKinds(), then the boss health (0: no boss), speed %, spawn interval (ms) and
// maximum of zombies alive at once.
module LevelCol {
    const BOSS_HP = 6;
    const SPEED = 7;
    const INTERVAL = 8;
    const MAX_ALIVE = 9;
    const COUNT = 10;
}

// Decides which zombies appear in a wave and when.
// Survival: endless waves computed from formulas. Adventure (campaign): fixed table of levels.
class WaveDirector {
    var speedMul as Float = 1.0;
    var spawnInterval as Float = 2.5;
    var maxAlive as Number = 3;
    var total as Number = 0;          // zombies in this wave
    var spawned as Number = 0;
    var bossHp as Number = 0;         // health of the level's boss (0: the kind's default)

    private var _crateAt as Number = -1;    // adventure: a crate appears once this many zombies came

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

    // ---- Adventure table (columns: LevelCol) ----

    static function columnKinds() as Array<Number> {
        return [ZombieKind.WALKER, ZombieKind.RUNNER, ZombieKind.BRUTE, ZombieKind.CRAWLER, ZombieKind.SPITTER,
            ZombieKind.BLOATER] as Array<Number>;
    }

    // Four worlds of three levels: crawlers come with world 2, spitters with world 3, bloaters with world 4,
    // and a boss closes each world.
    static function campaignLevel(level as Number) as Array<Number> {
        var table = [
            //  walk run brute crawl spit bloat boss  speed  ms   alive
            [5, 0, 0, 0, 0, 0, 0, 90, 3000, 2],
            [7, 2, 0, 0, 0, 0, 0, 100, 2600, 3],
            [6, 3, 1, 0, 0, 0, 5, 100, 2400, 3],
            [5, 2, 0, 4, 0, 0, 0, 105, 2400, 4],
            [6, 3, 1, 5, 0, 0, 0, 105, 2200, 4],
            [6, 3, 2, 5, 0, 0, 7, 110, 2100, 5],
            [5, 3, 1, 2, 3, 0, 0, 110, 2100, 5],
            [6, 4, 2, 3, 4, 0, 0, 115, 1900, 5],
            [6, 4, 2, 3, 5, 0, 9, 115, 1800, 6],
            [6, 4, 2, 2, 2, 4, 0, 120, 1800, 6],
            [8, 5, 3, 3, 3, 5, 0, 125, 1600, 6],
            [8, 6, 3, 3, 3, 4, 14, 125, 1500, 6]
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
        bossHp = 0;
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
        speedMul = row[LevelCol.SPEED].toFloat() / 100.0;
        spawnInterval = row[LevelCol.INTERVAL].toFloat() / 1000.0;
        maxAlive = row[LevelCol.MAX_ALIVE];
        _queue = [] as Array<Number>;
        var kinds = WaveDirector.columnKinds();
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
        // The boss comes last.
        bossHp = row[LevelCol.BOSS_HP];
        if (bossHp > 0) {
            _queue.add(ZombieKind.BOSS);
        }
        total = _queue.size();
        _reset();
        // From level 2, a crate shows up half way through the level.
        _crateAt = level >= 2 ? total / 2 : -1;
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

    // True once per level, when the scheduled crate is due.
    function crateDue() as Boolean {
        if (_crateAt >= 0 && spawned >= _crateAt) {
            _crateAt = -1;
            return true;
        }
        return false;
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
        _crateAt = -1;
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
