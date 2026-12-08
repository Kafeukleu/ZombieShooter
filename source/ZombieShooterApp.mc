import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

// Zombie Compass: turn around in real life to aim, shoot the zombies with your crossbow.
class ZombieShooterApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary or Null) as Void {
        Math.srand(System.getTimer());
    }

    function onStop(state as Dictionary or Null) as Void {
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [new TitleView(), new TitleDelegate()];
    }
}
