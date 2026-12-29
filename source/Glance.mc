import Toybox.Graphics;
import Toybox.Time;
import Toybox.WatchUi;
using Toybox.Application.Storage as Cache;

(:glance)
function forecastStep(data,now) {
    return greater(0,lesser(59,(now-data["start"]-1)/21600));
}

(:glance)
function savePoint(data) {
    Cache.setValue("cache",data);
    Cache.setValue("checked",Time.now().value());
}

(:glance)
function glancePlace() {
    var p=Cache.getValue("manual");
    return p==null ? Cache.getValue("lastGps") : p;
}

(:glance)
class WeatherGlance extends WatchUi.GlanceView {
    var place, data, visible=false, serial=0;
    function initialize() { GlanceView.initialize(); }

    function onShow() {
        loadLanguage();
        visible=true;
        serial++;
        place=glancePlace();
        data=null;
        if (place==null) { return; }
        var saved=Cache.getValue("cache") as Toybox.Lang.Dictionary or Null;
        if (valid(saved,place)) { data=saved; }
        var now=Time.now().value(), checked=Cache.getValue("checked");
        if (data!=null && data["wind"]!=null && checked!=null && now>=checked && now-checked<10800) { return; }
        // Throttle failed or interrupted attempts when scrolling through the loop.
        var attempt=Cache.getValue("glanceAttempt");
        if (attempt!=null && place[2].equals(attempt[0]) &&
            now>=attempt[1] && now-attempt[1]<900) { return; }
        Cache.setValue("glanceAttempt",[place[2],now]);
        try { new PointRequest(self,serial).fetch(place[2]); }
        catch (e) { /* A cached forecast is still useful without the phone. */ }
    }

    function onHide() { visible=false; }

    function received(id,code,body) {
        if (id!=serial || code!=200 || !valid(body,place)) { return; }
        var active=glancePlace();
        if (active==null || !valid(body,active)) { return; }
        var saved=Cache.getValue("cache") as Toybox.Lang.Dictionary or Null;
        if (valid(saved,active) && saved["start"]>(body as Toybox.Lang.Dictionary)["start"]) { return; }
        savePoint(body);
        data=body;
        if (visible) { WatchUi.requestUpdate(); }
    }

    function fit(dc,text,font,limit) {
        if (dc.getTextWidthInPixels(text,font)<=limit) { return text; }
        var n=text.length();
        while (n>0 && dc.getTextWidthInPixels(text.substring(0,n)+"…",font)>limit) { n--; }
        return text.substring(0,n)+"…";
    }

    function line(dc,text,y,size,color,right,limit) {
        var f=Graphics.getVectorFont({:face=>"RobotoCondensedBold",:size=>size});
        if (f==null) { f=Graphics.FONT_XTINY; }
        dc.setColor(color,Graphics.COLOR_TRANSPARENT);
        dc.drawText(right ? dc.getWidth()-2 : 2,y,f,fit(dc,text,f,limit),
            (right ? Graphics.TEXT_JUSTIFY_RIGHT : Graphics.TEXT_JUSTIFY_LEFT)|Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function onUpdate(dc) { render(dc,Time.now().value()); }

    function render(dc,now) {
        var w=dc.getWidth()-4, h=dc.getHeight();
        var name=place==null ? "WeatherLab" : place[3];
        if (name.find("Near ")==0) { name=name.substring(5,name.length()); }
        if (data==null || now>data["start"]+60*21600) {
            line(dc,name,h/3,27,0xE2FF24,false,w);
            line(dc,"START · WeatherLab",h*2/3,23,0xFFFFFF,false,w);
            return;
        }
        var k=forecastStep(data,now);
        var d=localInfo(data,place[5],k);
        var stamp=d.hour.format("%02d")+":"+d.min.format("%02d");
        line(dc,name,h*15/100,25,0xFFFFFF,false,w-75);
        line(dc,stamp,h*15/100,23,0xE2FF24,true,70);
        line(dc,decimal(data["t"][k])+"°C",h/2,41,0xFFFFFF,false,w/2);
        line(dc,decimal(data["p"][k])+" mm",h/2,23,0x13DDF7,true,w/2-3);
        var stale=now-data["start"]>129600;
        line(dc,conditionName(data["c"][k]),h*84/100,23,0xFFFFFF,false,w-97);
        var wind=data["wind"]==null ? "WeatherLab" : data["wind"][k]+" km/h";
        line(dc,stale ? tr("Old data","Régi adat") : wind,h*84/100,21,
             stale ? 0xFFBD54 : 0xFFFFFF,true,94);
    }
}
