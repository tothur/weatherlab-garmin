import Toybox.Application;
import Toybox.WatchUi;
import Toybox.Communications;
import Toybox.Position;
import Toybox.Time;
import Toybox.Timer;
import Toybox.Lang;
import Toybox.Math;
using Toybox.Application.Storage as Store;

(:glance)
class WeatherLab extends Application.AppBase {
    var view;
    function initialize() { AppBase.initialize(); loadLanguage(); }
    function getGlanceView() { return [new WeatherGlance()]; }
    function getInitialView() {
        view=new Forecast();
        return [view,new Controls(view)];
    }
    function onStop(state) {
        if (view!=null) { view.stopGps(); view.stopClock(); }
    }
}

(:glance)
function valid(data,place) {
    if (!(data instanceof Dictionary) || !place[2].equals(data["id"]) ||
        !(data["start"] instanceof Number) || !(data["z"] instanceof Dictionary) ||
        !(data["z"][place[5]] instanceof Array)) { return false; }
    var fields=["t","p","c","total"];
    // Older installs may still have the original four-field cache.
    if (data["wind"]!=null || data["bearing"]!=null || data["feels"]!=null) {
        fields.addAll(["wind","bearing","feels"]);
    }
    for (var i=0;i<fields.size();i++) {
        var a=data[fields[i]];
        if (!(a instanceof Array) || a.size()!=(i==3 ? 15 : 60)) { return false; }
        for (var j=0;j<a.size();j++) {
            if (!(a[j] instanceof Number) || (i==2 && (a[j]<0 || a[j]>7))) { return false; }
        }
    }
    return true;
}

class WeatherState extends WatchUi.View {
    var data, place, page=0, step=0, browsing=false, status="", started=false;
    var env, feeling=false;
    // Button browsing and a manually selected forecast are independent.
    var pinned=false, clockTimer, visible=false;
    var timer, locating=false, requestId=0;
    function initialize() { View.initialize(); env=new Environment(); }
    function statusText() {
        if (status==:noGps) { return tr("No GPS","Nincs GPS"); }
        if (status==:loading) { return tr("Updating…","Frissítés…"); }
        return status;
    }
    function onShow() {
        visible=true;
        if (started) { syncClock(); return; }
        started=true;
        var selected=Store.getValue("manual");
        if (selected!=null) { choose(selected,true); }
        else { locate(); }
    }
    function onHide() { visible=false; stopClock(); }
    function stopClock() {
        if (clockTimer!=null) { clockTimer.stop(); clockTimer=null; }
    }
    function syncClock() as Void {
        stopClock();
        if (data==null) { return; }
        var now=Time.now().value();
        var current=forecastStep(data,now);
        if (pinned && step==current) {
            pinned=false;
            WatchUi.requestUpdate();
        }
        if (!pinned && step!=current) {
            step=current;
            loadDay();
            WatchUi.requestUpdate();
        }
        // The forecast at the exact six-hour endpoint remains selected
        // through that second, matching forecastStep and the glance.
        if (visible && current<59) {
            var seconds=data["start"]+(current+1)*21600+1-now;
            clockTimer=new Timer.Timer();
            clockTimer.start(method(:syncClock),lesser(21601,greater(1,seconds))*1000,false);
        }
    }
    function away() {
        return data!=null && step!=forecastStep(data,Time.now().value());
    }
    function backToNow() {
        browsing=false;
        currentStep();
        loadDay();
        WatchUi.requestUpdate();
    }
    function stopGps() {
        if (locating) {
            locating=false;
            timer.stop();
            try { Position.enableLocationEvents(Position.LOCATION_DISABLE,null); }
            catch (e) { /* GPS permission can be unavailable. */ }
        }
    }
    function locate() {
        stopGps();
        Store.deleteValue("manual");
        requestId++;
        status="GPS…";
        place=Store.getValue("lastGps");
        restore();
        timer=new Timer.Timer();
        locating=true;
        timer.start(method(:timeout),30000,false);
        try { Position.enableLocationEvents(Position.LOCATION_ONE_SHOT,method(:fix)); }
        catch (e) { timeout(); }
    }
    function timeout() as Void {
        stopGps();
        status=:noGps;
        WatchUi.requestUpdate();
    }
    function fix(info as Position.Info) as Void {
        if (!locating) { return; }
        if (info.position==null || info.accuracy==Position.QUALITY_NOT_AVAILABLE ||
            info.accuracy==Position.QUALITY_LAST_KNOWN) {
            timeout(); return;
        }
        stopGps();
        var xy=info.position.toDegrees();
        choose(resolvePosition(xy[0],xy[1]),false);
    }
    function restore() {
        data=null;
        if (place!=null) {
            var cache=Store.getValue("cache");
            if (valid(cache,place)) { data=cache; }
        }
        page=0; browsing=false; feeling=false; env.reset();
        currentStep();
        WatchUi.requestUpdate();
    }
    function currentStep() {
        pinned=false; stopClock(); step=0;
        if (data!=null) {
            step=forecastStep(data,Time.now().value());
            syncClock();
        }
    }
    function choose(row,manual) {
        stopGps();
        place=row;
        Store.setValue(manual ? "manual" : "lastGps",place);
        status=:loading;
        restore();
        requestId++;
        var req=new PointRequest(self,requestId);
        try { req.fetch(place[2]); }
        catch (e) { received(requestId,-1,null); }
    }
    function received(id,code,body) {
        if (id!=requestId) { return; }
        if (code==200 && valid(body,place) && (data==null || body["start"]>=data["start"])) {
            var selected=pinned && data!=null ? data["start"]+(step+1)*21600 : null;
            data=body;
            savePoint(data);
            status="";
            if (selected!=null && selected>data["start"] && selected<=data["start"]+60*21600) {
                step=forecastStep(data,selected);
                syncClock();
            } else { currentStep(); }
            loadDay();
        } else { status="Offline"; }
        WatchUi.requestUpdate();
    }
    function loadDay() {
        if (page==3 && data!=null && place!=null) {
            env.load(place,data,isoDate(localInfo(data,place[5],step)));
        }
    }
    function move(delta) {
        if (data==null) { return; }
        if (page==4) {
            var block=(step/20+delta+3)%3;
            var current=forecastStep(data,Time.now().value());
            step=block==current/20 ? current : block*20;
        }
        else { step=(step+delta*(page==3 ? 4 : 1)+60)%60; }
        pinned=away();
        syncClock();
        loadDay();
        WatchUi.requestUpdate();
    }
}

(:glance)
class PointRequest {
    var owner,id;
    function initialize(v,n) { owner=v; id=n; }
    function fetch(key) {
        var url="https://tothur.github.io/weatherlab-garmin/"+key+".json";
        Communications.makeWebRequest(url,null,{
            :method=>Communications.HTTP_REQUEST_METHOD_GET,
            :responseType=>Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        },method(:done));
    }
    function done(code as Number,body as Null or Dictionary or String or ByteArray or Toybox.PersistedContent.Iterator) as Void { owner.received(id,code,body); }
}

class Controls extends WatchUi.BehaviorDelegate {
    var view;
    function initialize(v) { BehaviorDelegate.initialize(); view=v; }
    function onMenu() {
        var settings=new SettingsDelegate(view);
        WatchUi.pushView(settings.menu,settings,WatchUi.SLIDE_UP);
        return true;
    }
    function onKey(event) {
        var key=event.getKey();
        if (key==WatchUi.KEY_ENTER || key==WatchUi.KEY_START) { return startAction(); }
        return false;
    }
    // A tap can map to Select without coordinates. Keep hardware START
    // independent so it can still finish browsing at a future time.
    function onSelect() {
        if (view.away()) { return onBack(); }
        return startAction();
    }
    function startAction() {
        if (view.data==null) { showPlaces(view); return true; }
        if (view.page==0) { return onMenu(); }
        view.browsing=!view.browsing;
        WatchUi.requestUpdate();
        return true;
    }
    function onBack() {
        if (!view.browsing && !view.away()) { return false; }
        view.backToNow();
        return true;
    }
    function change(delta) {
        if (view.browsing) { view.move(delta); }
        else { view.page=(view.page+delta+5)%5; view.loadDay(); WatchUi.requestUpdate(); }
        return true;
    }
    function onNextPage() { return change(1); }
    function onPreviousPage() { return change(-1); }
    function onSwipe(event) {
        var dir=event.getDirection();
        if (dir==WatchUi.SWIPE_LEFT || dir==WatchUi.SWIPE_RIGHT) {
            view.move(dir==WatchUi.SWIPE_LEFT ? 1 : -1);
            return true;
        }
        view.browsing=false;
        return change(dir==WatchUi.SWIPE_UP ? 1 : -1);
    }
    function onTap(event) {
        var xy=event.getCoordinates();
        var y=xy[1];
        if (resetFromFooter(y)) { return true; }
        if (y<90) { showPlaces(view); return true; }
        if (view.page==0 && view.data!=null && y>=130 && y<=265 && view.data["feels"]!=null) {
            view.feeling=!view.feeling; WatchUi.requestUpdate(); return true;
        }
        return startAction();
    }
    function onHold(event) {
        return resetFromFooter(event.getCoordinates()[1]);
    }
    function resetFromFooter(y) {
        // Accept the whole bottom arc, including the offset warning layout.
        if (y<334 || !view.away()) { return false; }
        view.backToNow();
        return true;
    }
}

// Math.min and Math.max are missing on the epix2 runtime.
(:glance)
function lesser(a,b) { return a<b ? a : b; }
(:glance)
function greater(a,b) { return a>b ? a : b; }
