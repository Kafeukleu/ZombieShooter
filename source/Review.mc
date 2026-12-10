import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

// Store review from the watch: the store grants a token (WatchUi.makeReviewTokenRequest), then the
// system's review screen is shown with it (WatchUi.startUserReview). Watches whose system is older than
// 3.4.2 have neither, and are never asked.
//
// Garmin advises asking only players who are having a good time, and the store itself refuses requests
// made too often. So the game asks only at a good moment (a new Survival record, the adventure won),
// only players who came back (games, launches, days), at most a few times and months apart. There is no
// "do you like the game?" question first: everyone who is asked gets the same review screen.
module Review {
    const MIN_GAMES = 5;
    const MIN_LAUNCHES = 3;
    const MIN_DAYS = 2;            // after the first launch
    const MAX_ASKS = 3;            // review screens, ever
    const DAYS_BETWEEN = 90;       // between two review screens, or after a refusal from the store
    const DAY_SEC = 86400;

    // The rule, pure (unit tested). Times in seconds, 0 for never.
    function shouldAsk(positive as Boolean, games as Number, launches as Number, firstLaunch as Number,
            asks as Number, lastAsk as Number, now as Number) as Boolean {
        if (!positive || games < MIN_GAMES || launches < MIN_LAUNCHES || asks >= MAX_ASKS) {
            return false;
        }
        if (firstLaunch <= 0 || now - firstLaunch < MIN_DAYS * DAY_SEC) {
            return false;
        }
        return lastAsk <= 0 || now - lastAsk >= DAYS_BETWEEN * DAY_SEC;
    }

    function supported() as Boolean {
        return WatchUi has :makeReviewTokenRequest;
    }

    function now() as Number {
        return Time.now().value();
    }

    // True when this good moment (`positive`) is one to ask at.
    function isDue(positive as Boolean) as Boolean {
        return supported() && shouldAsk(positive, Prefs.gamesPlayed(), Prefs.launches(), Prefs.firstLaunch(),
            Prefs.reviewAsks(), Prefs.reviewLast(), now());
    }
}

// One review request. The token is asked for at once. The review screen is then shown by start(): on the
// player's next action on the result screen, or as soon as the token comes for the "Rate the game" option
// (with `optionsMenu`, and only while the options are still on screen).
// The watches older than 3.4.2 compile this too: the compiler accepts the review API there only inside
// an "if (WatchUi has :...)" block.
class ReviewRequest {
    private var _token as WatchUi.ReviewResponseToken or Null = null;
    private var _optionsMenu as Boolean;
    private var _waiting as Boolean = false;

    function initialize(optionsMenu as Boolean) {
        _optionsMenu = optionsMenu;
        if (WatchUi has :makeReviewTokenRequest) {
            _waiting = true;
            WatchUi.makeReviewTokenRequest(method(:onToken));
        }
    }

    // True until the store has answered.
    function waiting() as Boolean {
        return _waiting;
    }

    function onToken(status as WatchUi.ReviewRequestStatus, token as WatchUi.ReviewResponseToken or Null) as Void {
        _waiting = false;
        var granted = false;
        if (WatchUi has :REVIEW_REQUEST_STATUS_GRANTED) {
            granted = status == WatchUi.REVIEW_REQUEST_STATUS_GRANTED && token != null;
        }
        if (granted) {
            _token = token;
        } else if (WatchUi has :REVIEW_REQUEST_STATUS_DENIED) {
            if (status == WatchUi.REVIEW_REQUEST_STATUS_DENIED) {
                Prefs.onReviewDenied(Review.now());
            }
        }
        if (!_optionsMenu || !_optionsShown()) {
            return;
        }
        if (granted) {
            start();
        } else if (WatchUi has :showToast) {
            WatchUi.showToast(Rez.Strings.ReviewUnavailable, null);
        }
    }

    // True when a token is waiting for start().
    function ready() as Boolean {
        return _token != null;
    }

    // Shows the review screen. Returns false when there is no token (yet) or the system refused.
    function start() as Boolean {
        var token = _token;
        _token = null;
        if (token == null) {
            return false;
        }
        if (WatchUi has :startUserReview) {
            try {
                WatchUi.startUserReview(token);
            } catch (e) {
                return false;
            }
            Prefs.onReviewShown(Review.now());
            return true;
        }
        return false;
    }

    // The answer may come late: the review screen must not open over a game started meanwhile.
    private function _optionsShown() as Boolean {
        if (WatchUi has :getCurrentView) {
            return WatchUi.getCurrentView()[1] instanceof OptionsDelegate;
        }
        return false;
    }
}
