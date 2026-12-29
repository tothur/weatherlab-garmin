import Toybox.Math;
import Toybox.Time;
import Toybox.Time.Gregorian;
using Toybox.Application.Storage as Saved;
import Toybox.WatchUi;

// Rows contain latitude, longitude, stable feed key, name, country, zone, aliases.
function nearestRow(chunks, lat, lon) {
    var best=null, score=2.0, rad=0.017453293, scale=Math.cos(lat*rad);
    for (var i=0;i<chunks.size();i++) {
        var rows=WatchUi.loadResource(chunks[i]);
        for (var j=0;j<rows.size();j++) {
            var r=rows[j];
            var dy=Math.sin((r[0]-lat)*rad/2);
            if (dy*dy>score) { continue; }
            var dx=Math.sin((r[1]-lon)*rad/2);
            var d=dy*dy+scale*Math.cos(r[0]*rad)*dx*dx;
            if (d<score) { best=r; score=d; }
        }
    }
    return best;
}

function resolvePosition(lat,lon) {
    var place=nearestRow(getCities(),lat,lon);
    if (lat>=44 && lat<=54 && lon>=8 && lon<=26) {
        place[2]=nearestRow(getGrid(),lat,lon)[2];
        place.add(true); // A GPS grid selection, including when saved as a favourite.
    }
    return place;
}

function searchCities(text) {
    var start=0, end=text.length();
    while (start<end && text.substring(start,start+1).equals(" ")) { start++; }
    while (end>start && text.substring(end-1,end).equals(" ")) { end--; }
    if (start==end) { return []; }
    var query=text.substring(start,end).toLower(), ascii="";
    var accents="áéíóöőúüű", letters="aeiooouuu";
    for (var i=0;i<query.length();i++) {
        var ch=query.substring(i,i+1);
        var pos=accents.find(ch);
        ascii+=(pos==null ? ch : letters.substring(pos,pos+1));
    }
    // Catalog entries already contain folded names and aliases. Only use
    // the original spelling as a fallback for other accented scripts.
    var original=false;
    for (var k=0;k<ascii.length();k++) {
        if (ascii.substring(k,k+1).toCharArray()[0].toNumber()>127) { original=true; break; }
    }
    var chunks=getCities(), first=[], other=[];
    for (var n=0;n<chunks.size();n++) {
        var rows=WatchUi.loadResource(chunks[n]);
        for (var j=0;j<rows.size();j++) {
            var r=rows[j], match=r[6].find(ascii);
            if (match==0 || (original && r[3].toLower().find(query)==0)) {
                if ((match==0 && r[6].find("|")==ascii.length()) || (original && r[3].toLower().equals(query))) { var exact=[r]; exact.addAll(first); first=exact; }
                else if (first.size()<25) { first.add(r); }
            } else if (match!=null && other.size()<15) { other.add(r); }
        }
    }
    first.addAll(other);
    return first;
}

function favIndex(list,p) {
    for (var i=0;i<list.size();i++) {
        if (list[i][2].equals(p[2]) && list[i][3].equals(p[3])) { return i; }
    }
    return -1;
}

function utcStamp(value) {
    if (value==null) { return "—"; }
    var t=Gregorian.utcInfo(new Time.Moment(value),Time.FORMAT_SHORT);
    var date=hungarian ? t.month.format("%02d")+"."+t.day.format("%02d") : monthsEN[t.month]+" "+t.day;
    return date+"  "+t.hour.format("%02d")+":"+t.min.format("%02d")+" UTC";
}

function showPlaces(view) {
    var delegate=new PlacesDelegate(view);
    WatchUi.pushView(delegate.menu,delegate,WatchUi.SLIDE_UP);
}

class SettingsDelegate extends WatchUi.Menu2InputDelegate {
    var view, menu;
    function initialize(v) {
        Menu2InputDelegate.initialize();
        view=v;
        menu=new WatchUi.Menu2({:title=>tr("Settings","Beállítások")});
        menu.addItem(new WatchUi.MenuItem(tr("Location","Helyszín"),view.place==null ? null : view.place[3],:location,null));
        menu.addItem(new WatchUi.MenuItem(tr("Information","Információ"),tr("Forecast updates","Adatfrissítés"),:info,null));
        menu.addItem(new WatchUi.MenuItem(tr("Language","Nyelv"),languageName(languageChoice()),:language,null));
    }
    function onSelect(item) {
        var id=item.getId();
        if (id==:location) {
            var places=new PlacesDelegate(view);
            WatchUi.switchToView(places.menu,places,WatchUi.SLIDE_UP);
            return;
        }
        if (id==:language) {
            var languages=new WatchUi.Menu2({:title=>"Language / Nyelv"});
            for (var n=0;n<3;n++) {
                languages.addItem(new WatchUi.MenuItem(languageName(n),null,n,null));
            }
            languages.setFocus(languageChoice());
            WatchUi.switchToView(languages,new LanguageDelegate(),WatchUi.SLIDE_IMMEDIATE);
            return;
        }
        if (id==:info) {
            var info=new WatchUi.Menu2({:title=>tr("Information","Információ")});
            var run=view.data==null ? null : view.data["start"];
            info.addItem(new WatchUi.MenuItem("AIFS Single 2.0",utcStamp(run),:run,null));
            info.addItem(new WatchUi.MenuItem(tr("Downloaded","Letöltve"),utcStamp(run==null ? null : Saved.getValue("checked")),:sync,null));
            info.addItem(new WatchUi.MenuItem(tr("UV and daylight","UV és napidők"),"Open-Meteo",:uv,null));
            info.addItem(new WatchUi.MenuItem(tr("Precipitation","Csapadék"),tr("Previous 6 hours","Előző 6 óra"),:rain,null));
            info.addItem(new WatchUi.MenuItem("WeatherLab",tr("Experimental forecast","Kísérleti előrejelzés"),:about,null));
            WatchUi.pushView(info,new WatchUi.Menu2InputDelegate(),WatchUi.SLIDE_UP);
            return;
        }
    }
}

class PlacesDelegate extends WatchUi.Menu2InputDelegate {
    var view, rows, menu, extras=0, favourites;
    function initialize(v) {
        Menu2InputDelegate.initialize();
        view=v;
        menu=new WatchUi.Menu2({:title=>tr("Location","Helyszín")});
        favourites=Saved.getValue("favorites");
        if (favourites==null) { favourites=[]; }
        rows=favourites.size()>0 ? favourites : WatchUi.loadResource(getCities()[0]).slice(0,8);
        addActions();
        if (view.place!=null) {
            var remove=favIndex(favourites,view.place)>=0;
            menu.addItem(new WatchUi.MenuItem(remove ? tr("Remove favourite","Kedvenc törlése") : tr("Save favourite","Mentés"),view.place[3],:save,null));
            extras++;
        }
        addPlaces();
    }
    function addActions() {
        menu.addItem(new WatchUi.MenuItem(tr("Current location","Jelenlegi hely"),"GPS",:gps,null));
        menu.addItem(new WatchUi.MenuItem(tr("Search","Keresés"),null,:search,null));
    }
    function addPlaces() {
        for (var j=0;j<rows.size();j++) {
            menu.addItem(new WatchUi.MenuItem(rows[j][3],rows==favourites ? tr("Favourite · ","Kedvenc · ")+rows[j][4] : rows[j][4],j,null));
        }
    }
    function results(matches) {
        // Keep both actions in the menu so it never becomes empty. The
        // TextPicker owns dismissal and reveals this same menu on return.
        menu.setFocus(1);
        for (var j=rows.size()+1+extras;j>=2;j--) { menu.deleteItem(j); }
        extras=0;
        rows=matches;
        menu.setTitle(rows.size()==0 ? tr("No matches","Nincs találat") : tr("Results","Találatok"));
        addPlaces();
        menu.setFocus(rows.size()==0 ? 1 : 2);
        WatchUi.requestUpdate();
    }
    function onSelect(item) {
        var id=item.getId();
        if (id==:search) {
            WatchUi.pushView(new WatchUi.TextPicker(""),new SearchDelegate(self),WatchUi.SLIDE_UP);
            return;
        }
        if (id==:save) {
            var index=favIndex(favourites,view.place);
            if (index>=0) { favourites.remove(favourites[index]); }
            else { favourites.add(view.place); }
            Saved.setValue("favorites",favourites);
            var fresh=new PlacesDelegate(view);
            WatchUi.switchToView(fresh.menu,fresh,WatchUi.SLIDE_IMMEDIATE);
            return;
        }
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        if (id==:gps) { view.locate(); }
        else { view.choose(rows[id],true); }
    }
}

class SearchDelegate extends WatchUi.TextPickerDelegate {
    var places;
    function initialize(parent) { TextPickerDelegate.initialize(); places=parent; }
    function onTextEntered(text,changed) {
        places.results(searchCities(text));
        return true;
    }
    function onCancel() { return true; }
}


class LanguageDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() { Menu2InputDelegate.initialize(); }
    function onSelect(item) {
        Saved.setValue("language",item.getId());
        loadLanguage();
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        WatchUi.requestUpdate();
    }
}
