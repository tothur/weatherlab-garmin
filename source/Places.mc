import Toybox.Math;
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
    var chunks=getCities(), first=[], other=[];
    for (var n=0;n<chunks.size();n++) {
        var rows=WatchUi.loadResource(chunks[n]);
        for (var j=0;j<rows.size();j++) {
            var r=rows[j], match=r[6].find(ascii);
            if (match==0 || r[3].toLower().find(query)==0) {
                if (r[3].toLower().equals(query)) { var exact=[r]; exact.addAll(first); first=exact; }
                else if (first.size()<25) { first.add(r); }
            } else if (match!=null && other.size()<15) { other.add(r); }
        }
    }
    first.addAll(other);
    return first;
}

function showPlaces(view) {
    var delegate=new PlacesDelegate(view);
    WatchUi.pushView(delegate.menu,delegate,WatchUi.SLIDE_UP);
}

class PlacesDelegate extends WatchUi.Menu2InputDelegate {
    var view, rows, menu;
    function initialize(v) {
        Menu2InputDelegate.initialize();
        view=v;
        menu=new WatchUi.Menu2({:title=>"Helyszín"});
        rows=WatchUi.loadResource(getCities()[0]).slice(0,8);
        addActions();
        addPlaces();
    }
    function addActions() {
        menu.addItem(new WatchUi.MenuItem("Jelenlegi hely","GPS",:gps,null));
        menu.addItem(new WatchUi.MenuItem("Keresés",null,:search,null));
    }
    function addPlaces() {
        for (var j=0;j<rows.size();j++) {
            menu.addItem(new WatchUi.MenuItem(rows[j][3],rows[j][4],j,null));
        }
    }
    function results(matches) {
        // Keep both actions in the menu so it never becomes empty. The
        // TextPicker owns dismissal and reveals this same menu on return.
        menu.setFocus(1);
        for (var j=rows.size()+1;j>=2;j--) { menu.deleteItem(j); }
        rows=matches;
        menu.setTitle(rows.size()==0 ? "Nincs találat" : "Találatok");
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
