import Toybox.Communications;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;
using Toybox.Application.Storage as UVStore;

function isoDate(d) {
    return d.year+"-"+d.month.format("%02d")+"-"+d.day.format("%02d");
}

function solarClock(series) {
    if (!(series instanceof Array) || series.size()==0 || !(series[0] instanceof String)
        || series[0].length()<16) { return "—"; }
    return series[0].substring(11,16);
}

// Return only a complete local day. A missing hour cannot be counted as UV zero.
function decodeUV(body,date) {
    if (!(body instanceof Dictionary)) { return null; }
    var h=body["hourly"], d=body["daily"];
    if (!(h instanceof Dictionary) || !(d instanceof Dictionary)) { return null; }
    var times=h["time"], values=h["uv_index"], hours=[], peak=-1, at=0;
    if (!(times instanceof Array) || !(values instanceof Array) ||
        times.size()!=24 || values.size()!=24) { return null; }
    for (var i=0;i<24;i++) {
        var v=values[i];
        if (!(times[i] instanceof String) || !times[i].equals(date+"T"+i.format("%02d")+":00") ||
            (!(v instanceof Float) && !(v instanceof Number) && !(v instanceof Double)) ||
            v<0 || v>100) { return null; }
        var n=(v*100+0.5).toNumber();
        hours.add(n);
        if (n>peak) { peak=n; at=i; }
    }
    return {"values"=>hours,"peak"=>peak,"at"=>at,
            "rise"=>solarClock(d["sunrise"]),"set"=>solarClock(d["sunset"])};
}

class Environment {
    var key,day,loading=false,failed=false,serial=0;
    function reset() {
        serial++; key=null; day=null; loading=false; failed=false;
    }
    function load(place,data,date) {
        // GPS resolves to a model node. Send only public forecast coordinates.
        var lat=data["lat"],lon=data["lon"];
        if (place.size()<8 || lat==null || lon==null) { lat=place[0]; lon=place[1]; }
        var zone=place[5], id=lat.format("%.3f")+"|"+lon.format("%.3f")+"|"+zone+"|"+date;
        if (id.equals(key) && loading) { return; }
        reset();
        key=id;
        var cached=UVStore.getValue("uvDay") as Dictionary or Null;
        if (cached!=null && id.equals(cached["key"])) {
            var age=Time.now().value()-cached["checked"];
            if (age>=0 && age<86400) { day=cached["day"]; }
            if (age>=0 && age<10800) { return; }
        }
        loading=true;
        var req=new UVRequest(self,serial,date);
        try { req.fetch(lat,lon,zone); }
        catch (e) { received(serial,null); }
    }
    function received(id,result) {
        if (id!=serial) { return; }
        loading=false; failed=result==null;
        if (!failed) {
            day=result;
            UVStore.setValue("uvDay",{"key"=>key,"day"=>day,"checked"=>Time.now().value()});
        }
        WatchUi.requestUpdate();
    }
}

class UVRequest {
    var owner,id,date;
    function initialize(env,n,day) { owner=env; id=n; date=day; }
    function fetch(lat,lon,zone) {
        Communications.makeWebRequest("https://api.open-meteo.com/v1/forecast",
            {"latitude"=>lat.format("%.3f"),"longitude"=>lon.format("%.3f"),
             "hourly"=>"uv_index","daily"=>"sunrise,sunset","timezone"=>zone,
             "start_date"=>date,"end_date"=>date},
            {:method=>Communications.HTTP_REQUEST_METHOD_GET,
             :responseType=>Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON},
            method(:done));
    }
    function done(code as Number,body as Null or Dictionary or String or ByteArray or Toybox.PersistedContent.Iterator) as Void {
        owner.received(id,code==200 ? decodeUV(body,date) : null);
    }
}
