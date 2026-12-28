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
    var query=text.toLower(), ascii="";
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

function showPlaces(view,rows) {
    var menu=new WatchUi.Menu2({:title=>"Helyszín"});
    menu.addItem(new WatchUi.MenuItem("Jelenlegi hely","GPS",:gps,null));
    menu.addItem(new WatchUi.MenuItem("Keresés",rows!=null && rows.size()==0 ? "Nincs találat" : null,:search,null));
    if (rows==null) { rows=WatchUi.loadResource(getCities()[0]).slice(0,8); }
    for (var j=0;j<rows.size();j++) {
        menu.addItem(new WatchUi.MenuItem(rows[j][3],rows[j][4],j,null));
    }
    WatchUi.pushView(menu,new PlacesDelegate(view,rows),WatchUi.SLIDE_UP);
}

class PlacesDelegate extends WatchUi.Menu2InputDelegate {
    var view, rows;
    function initialize(v,r) { Menu2InputDelegate.initialize(); view=v; rows=r; }
    function onSelect(item) {
        var id=item.getId();
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        if (id==:search) {
            WatchUi.pushView(new WatchUi.TextPicker(""),new SearchDelegate(view),WatchUi.SLIDE_UP);
        } else if (id==:gps) { view.locate(); }
        else { view.choose(rows[id],true); }
    }
}

class SearchDelegate extends WatchUi.TextPickerDelegate {
    var view;
    function initialize(v) { TextPickerDelegate.initialize(); view=v; }
    function onTextEntered(text,changed) {
        showPlaces(view,searchCities(text));
        return true;
    }
    function onCancel() { return true; }
}
