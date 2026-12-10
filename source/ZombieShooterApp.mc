import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

// Zombie Shooter FPS: turn around in real life to aim, shoot the zombies with your crossbow.
// (:glance): the glance process also starts this class, then only calls getGlanceView().
(:glance)
class ZombieShooterApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary or Null) as Void {
        Math.srand(System.getTimer());
    }

    function onStop(state as Dictionary or Null) as Void {
    }

    // The game itself: never called in the glance process (so glance refreshes are not counted as launches).
    (:typecheck(disableGlanceCheck))
    function getInitialView() as [Views] or [Views, InputDelegates] {
        Prefs.addLaunch(Review.now());
        return [new TitleView(), new TitleDelegate()];
    }

    function getGlanceView() as [WatchUi.GlanceView] or [WatchUi.GlanceView, WatchUi.GlanceViewDelegate] or Null {
        return [new ZombieGlanceView()];
    }
}
