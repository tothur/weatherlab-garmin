import Toybox.Test;
import Toybox.WatchUi;
(:test)
function cities(logger) {
    var p=resolvePosition(47.498,19.04);
    Test.assertEqual(p[3],"Budapest");
    Test.assertEqual(p[2],"1920000_4763464");
    Test.assertEqual(resolvePosition(48.21,16.37)[3],"Vienna");
    Test.assertEqual(searchCities("Bécs")[0][3],"Vienna");
    Test.assertEqual(searchCities("München")[0][3],"Munich");
    Test.assertEqual(searchCities("Biskupin")[0][4],"PL");
    return true;
}
(:test)
function paging(logger) {
    var v=new Forecast();
    v.data={"start"=>Toybox.Time.now().value()-1000};
    var c=new Controls(v);
    c.onNextPage();
    Test.assertEqual(v.page,1);
    c.onKey(new ControlEvent(0,0)); c.onNextPage();
    Test.assertEqual(v.step,1);
    c.onKey(new ControlEvent(0,0)); c.onNextPage();
    Test.assertEqual(v.page,2);
    c.onNextPage(); Test.assertEqual(v.page,3);
    v.move(1); Test.assertEqual(v.step,5);
    c.onNextPage(); Test.assertEqual(v.page,4);
    v.move(1); Test.assertEqual(v.step,20);
    v.move(1); Test.assertEqual(v.step,40);
    v.move(1); Test.assertEqual(v.step,0);
    return true;
}

(:test)
function renderScreens(logger) {
    var buf=Toybox.Graphics.createBufferedBitmap({:width=>416,:height=>416}).get();
    var dc=buf.getDc();
    var v=new Forecast();
    v.onUpdate(dc);
    v.place=searchCities("Biskupin")[0];
    var d={"id"=>v.place[2],"start"=>1798416000,"z"=>{v.place[5]=>[0,60]},
           "t"=>[],"p"=>[],"c"=>[],"total"=>[]};
    for (var k=0;k<60;k++) {
        d["t"].add([70,364,446,458][k%4]);
        d["p"].add([51,27,159,2][k%4]);
        d["c"].add(k%8);
        if (k%4==0) { d["total"].add(239); }
    }
    Test.assert(valid(d,v.place));
    Test.assert(!valid(d,resolvePosition(47.498,19.04)));
    v.data=d;
    for (var page=0;page<5;page++) { v.page=page; v.onUpdate(dc); }
    v.page=0;
    d["wind"]=[]; Test.assert(!valid(d,v.place)); d["bearing"]=[]; d["feels"]=[];
    for (var i=0;i<60;i++) {
        d["wind"].add(14); d["bearing"].add((i*45)%360); d["feels"].add(-1234);
    }
    Test.assert(valid(d,v.place));
    v.env.day={"values"=>[0,0,0,0,0,0,0,0,0,30,80,110,45,25,15,10,0,0,0,0,0,0,0,0],"peak"=>110,"at"=>11,"rise"=>"07:31","set"=>"15:59"};
    v.data=d;
    v.feeling=true;
    v.onUpdate(dc);
    v.feeling=false;
    v.currentStep();
    Test.assertEqual(v.clock(v.info(2)),"19:00");
    Test.assertEqual(v.dateTag(v.info(3)),"DEC 29");
    Test.assertEqual(decimal(-156),tr("-1.6","-1,6"));
    logger.debug("4,5 width="+v.width(dc,"4,5",136)+" height="+dc.getFontHeight(v.font(136)));
    logger.debug("Title width="+v.width(dc,"Budapest",34));
    for (var page=0;page<5;page++) {
        v.page=page;
        for (var n=0;n<4;n++) {
            v.step=[2,20,40,59][n];
            v.onUpdate(dc);
        }
    }
    v.timeout();
    Test.assertEqual(v.statusText(),tr("No GPS","Nincs GPS"));
    v.received(0,-1,null);
    Test.assertEqual(v.statusText(),"Offline");
    Test.assert(v.data!=null);
    return true;
}
(:test)
function nearAndFar(logger) {
    var p=resolvePosition(47.61,18.64);
    Test.assert(p[3].find("Near ")==null);
    var remote=resolvePosition(-33.87,151.21);
    Test.assertEqual(remote[3],"Sydney");
    Test.assertEqual(remote[2],searchCities("Sydney")[0][2]);
    var v=new Forecast();
    v.status=:loading; v.requestId=2;
    v.received(1,-1,null);
    Test.assertEqual(v.statusText(),tr("Updating…","Frissítés…"));
    return true;
}

(:test)
function glanceRendering(logger) {
    var g=Toybox.Application.getApp().getGlanceView()[0] as WeatherGlance;
    var buf=Toybox.Graphics.createBufferedBitmap({:width=>274,:height=>103}).get();
    var dc=buf.getDc();
    g.onUpdate(dc);
    g.place=searchCities("Biskupin")[0];
    var start=1798416000;
    var d={"id"=>g.place[2],"start"=>start,"z"=>{g.place[5]=>[0,60]},
           "t"=>[],"p"=>[],"c"=>[],"total"=>[]};
    for (var k=0;k<60;k++) {
        d["t"].add(-1234); d["p"].add(1567); d["c"].add(k%8);
        if (k%4==0) { d["total"].add(6268); }
    }
    g.data=d;
    Test.assertEqual(forecastStep(d,start+21600),0);
    Test.assertEqual(forecastStep(d,start+21601),1);
    Test.assertEqual(forecastStep(d,start+60*21600),59);
    for (var j=0;j<=8;j++) { g.render(dc,start+j*21600+1); }
    g.render(dc,start+60*21600+1);
    var f=Toybox.Graphics.getVectorFont({:face=>"RobotoCondensedBold",:size=>25});
    var name=g.fit(dc,g.place[3],f,195);
    Test.assert(name.length()<g.place[3].length());
    Test.assert(dc.getTextWidthInPixels(name,f)<=195);
    return true;
}

(:test)
function searchSubmission(logger) {
    var places=new PlacesDelegate(new Forecast());
    var menu=places.menu;
    var picker=new SearchDelegate(places);
    Test.assert(picker.onTextEntered("  Budapest ",true));
    Test.assertEqual(menu.getItem(2).getLabel(),"Budapest");
    Test.assertEqual(menu.getItem(2).getId(),0);
    Test.assert(picker.onTextEntered("Bécs",true));
    Test.assertEqual(menu.getItem(2).getLabel(),"Vienna");
    Test.assert(picker.onCancel());
    Test.assertEqual(menu.getItem(2).getLabel(),"Vienna");
    Test.assert(picker.onTextEntered("zzzzqqq",true));
    Test.assertEqual(places.rows.size(),0);
    Test.assertEqual(menu.getItem(1).getId(),:search);
    Test.assert(picker.onTextEntered("debrec",true));
    Test.assertEqual(menu.getItem(2).getLabel(),"Debrecen");
    Test.assertEqual(places.rows[menu.getItem(2).getId()][3],"Debrecen");
    return true;
}

(:test)
function uvCoverage(logger) {
    var hours=new [24],times=[],date="2026-12-28";
    for (var i=0;i<24;i++) {
        hours[i]=i==11 ? 1.1 : 0.0;
        times.add(date+"T"+i.format("%02d")+":00");
    }
    var body={"hourly"=>{"uv_index"=>hours,"time"=>times},
              "daily"=>{"sunrise"=>[date+"T07:31"],"sunset"=>[date+"T15:59"]}};
    var d=decodeUV(body,date);
    Test.assertEqual(d["peak"],110);
    Test.assertEqual(d["at"],11);
    Test.assertEqual(d["rise"],"07:31");
    Test.assertEqual(d["set"],"15:59");
    Test.assert(decodeUV(body,"2026-12-29")==null);
    hours[2]=null;
    Test.assert(decodeUV(body,date)==null);
    var env=new Environment();
    env.day=d; env.received(0,null);
    Test.assert(env.failed && env.day==d);
    env.reset(); env.received(0,d);
    Test.assert(env.day==null);
    return true;
}

(:test)
function savedPlaces(logger) {
    var p=searchCities("Budapest")[0], q=searchCities("Debrecen")[0];
    Test.assertEqual(favIndex([p,q],q),1);
    Test.assertEqual(favIndex([p],q),-1);
    Test.assertEqual(utcStamp(1798416000),tr("DEC 28  00:00 UTC","12.28  00:00 UTC"));
    return true;
}

(:test)
class ControlEvent {
    var xy;
    function initialize(x,y) { xy=[x,y]; }
    function getCoordinates() { return xy; }
    function getKey() { return WatchUi.KEY_ENTER; }
}

(:test)
function returnToNow(logger) {
    var v=new Forecast();
    var c=new Controls(v);
    var now=Toybox.Time.now().value();
    Test.assert(!c.onBack());
    v.data={"start"=>now-50000};
    v.currentStep();
    Test.assertEqual(v.step,2);
    for (var i=0;i<5;i++) {
        v.page=i;
        v.browsing=i!=0;
        v.move(1);
        Test.assert(v.away() && v.pinned);
        Test.assert(c.onBack());
        Test.assertEqual(v.page,i);
        Test.assertEqual(v.step,2);
        Test.assert(!v.pinned && !v.browsing && !c.onBack());
        v.move(-1);
        Test.assert(c.onTap(new ControlEvent(208,375)));
        Test.assertEqual(v.step,2);
        Test.assertEqual(v.page,i);
    }
    v.page=1;
    v.move(1);
    Test.assert(c.onTap(new ControlEvent(259,344)) && !v.away());
    v.move(1);
    Test.assert(c.onHold(new ControlEvent(259,375)) && !v.away());
    v.move(1);
    Test.assert(c.onSelect() && !v.away());
    c.onKey(new ControlEvent(0,0)); c.onNextPage(); c.onKey(new ControlEvent(0,0));
    Test.assert(!v.browsing && v.pinned);
    c.onNextPage();
    Test.assertEqual(v.step,3);
    Test.assert(c.onBack());
    Test.assertEqual(v.step,2);
    v.data["start"]=now-68000;
    v.syncClock();
    Test.assertEqual(v.step,3);
    v.move(1);
    v.data["start"]=now-90000;
    v.syncClock();
    Test.assert(!v.pinned);
    v.data["start"]=now-112000;
    v.syncClock();
    Test.assertEqual(v.step,5);
    v.page=4;
    v.move(1); v.move(1); v.move(1);
    Test.assertEqual(v.step,5);
    return true;
}

(:test)
function translations(logger) {
    var system=Toybox.System.LANGUAGE_HUN;
    Test.assert(useHungarian(0,system));
    Test.assert(!useHungarian(0,Toybox.System.LANGUAGE_ENG));
    Test.assert(!useHungarian(0,Toybox.System.LANGUAGE_FRE));
    Test.assert(!useHungarian(1,system));
    Test.assert(useHungarian(2,Toybox.System.LANGUAGE_ENG));
    var original=hungarian;
    var view=new Forecast();
    view.status=:loading;
    for (var i=0;i<2;i++) {
        hungarian=i==1;
        var places=new PlacesDelegate(view);
        Test.assertEqual(places.menu.getItem(1).getLabel(),i==0 ? "Search" : "Keresés");
        var settings=new SettingsDelegate(view);
        Test.assertEqual(settings.menu.getItem(0).getId(),:location);
        Test.assertEqual(settings.menu.getItem(1).getId(),:info);
        Test.assertEqual(places.menu.getItem(2).getId(),0);
        Test.assertEqual(settings.menu.getItem(2).getLabel(),i==0 ? "Language" : "Nyelv");
        Test.assertEqual(view.statusText(),i==0 ? "Updating…" : "Frissítés…");
        Test.assertEqual(conditionName(4),i==0 ? "Rain" : "Eső");
        Test.assertEqual(decimal(-156),i==0 ? "-1.6" : "-1,6");
        Test.assertEqual(utcStamp(1798416000),i==0 ? "DEC 28  00:00 UTC" : "12.28  00:00 UTC");
        renderScreens(logger);
        glanceRendering(logger);
    }
    hungarian=original;
    return true;
}
