import Toybox.Graphics;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;
import Toybox.Math;

const LIME=0xE2FF24;
const CYAN=0x13DDF7;
const WHITE=0xFFFFFF;
const MUTED=0x9CA1AB;
const TRACK=0x35373C;

(:glance)
function decimal(hundredths) {
    var v=(hundredths.abs()+5)/10;
    return (hundredths<0 && v>0 ? "-" : "")+(v/10)+","+(v%10);
}

(:glance)
function localInfo(data,zone,k) {
    var shifts=data["z"][zone], offset=0;
    for (var i=0;i<shifts.size() && shifts[i]<=k;i+=2) { offset=shifts[i+1]; }
    return Gregorian.utcInfo(new Time.Moment(data["start"]+(k+1)*21600+offset*60),Time.FORMAT_SHORT);
}

(:glance)
const weather=["Derült","Gyengén felhős","Felhős","Borult","Eső","Havazás","Havas eső","Csapadék"];

class Forecast extends WeatherState {
    var fonts={}, logo;
    const days=["","V","H","K","Sze","Cs","P","Szo"];
    const full=["","Vasárnap","Hétfő","Kedd","Szerda","Csütörtök","Péntek","Szombat"];
    const months=["","JAN","FEB","MÁR","ÁPR","MÁJ","JÚN","JÚL","AUG","SZE","OKT","NOV","DEC"];

    function initialize() {
        WeatherState.initialize();
        logo=WatchUi.loadResource(Rez.Drawables.Logo);
    }
    function font(size) {
        if (fonts[size]==null) {
            var f=Graphics.getVectorFont({:face=>"RobotoCondensedBold",:size=>size});
            fonts[size]=(f!=null ? f : Graphics.FONT_SMALL);
        }
        return fonts[size];
    }
    function ink(dc,col) { dc.setColor(col,Graphics.COLOR_TRANSPARENT); }
    function label(dc,x,y,size,col,str) {
        ink(dc,col);
        dc.drawText(x,y,font(size),str,Graphics.TEXT_JUSTIFY_CENTER|Graphics.TEXT_JUSTIFY_VCENTER);
    }
    function width(dc,s,size) { return dc.getTextWidthInPixels(s,font(size)); }
    function header(dc) {
        var name=place==null ? "WeatherLab" : place[3];
        if (name.find("Near ")==0) { name=name.substring(5,name.length()); }
        var size=34;
        while (size>20 && width(dc,name,size)>206) { size-=2; }
        if (width(dc,name,size)>206) {
            // Free the logo column and split at a word or hyphen in the
            // wider, lower part of the circular screen.
            var split=0,best=999;
            for (var i=1;i<name.length();i++) {
                var sep=name.substring(i-1,i);
                var w1=width(dc,name.substring(0,i),20);
                var w2=width(dc,name.substring(i,name.length()),20);
                var cost=(w1-w2).abs()+((sep.equals(" ") || sep.equals("-")) ? 0 : 200);
                if (w1<=204 && w2<=268 && cost<best) { split=i; best=cost; }
            }
            if (split>0) {
                label(dc,208,46,20,WHITE,name.substring(0,split));
                label(dc,208,69,20,WHITE,name.substring(split,name.length()));
                return;
            }
            var n=name.length();
            while (n>0 && width(dc,name.substring(0,n)+"…",size)>206) { n--; }
            name=name.substring(0,n)+"…";
        }
        dc.drawBitmap(208-(width(dc,name,size)+44)/2,42,logo);
        label(dc,230,60,size,WHITE,name);
    }
    function onUpdate(dc) {
        dc.setColor(WHITE,0);
        dc.clear();
        dc.setAntiAlias(true);
        header(dc);
        if (data==null) {
            label(dc,208,175,38,LIME,status);
            label(dc,208,236,26,WHITE,"START · Helyszín");
            label(dc,208,279,20,MUTED,"WeatherLab · AIFS");
            return;
        }
        if (page==0) { overview(dc); }
        else if (page==1) { chart(dc); }
        else { outlook(dc); }
        var note=status;
        if (Time.now().value()>data["start"]+129600) { note="Régi adat"; }
        if (!note.equals("") || browsing) {
            label(dc,208,373,20,LIME,note.equals("") ? "‹   Böngészés   ›" : note);
        } else {
            for (var i=0;i<3;i++) {
                ink(dc,page==i ? LIME : TRACK);
                dc.fillCircle(184+24*i,374,6);
            }
        }
    }
    function info(k) { return localInfo(data,place[5],k); }
    function dateTag(d) { return months[d.month]+" "+d.day; }
    function clock(d) { return d.hour.format("%02d")+":"+d.min.format("%02d"); }
    function overview(dc) {
        var d=info(step);
        var day=step<4 ? full[d.day_of_week] : dateTag(d);
        label(dc,208,110,32,LIME,day+" · "+clock(d));
        var t=decimal(data["t"][step]);
        var size=136;
        while (size>80 && width(dc,t,size)>282) { size-=8; }
        label(dc,178,194,size,WHITE,t);
        label(dc,184+width(dc,t,size)/2+26,166,52,WHITE,"°C");
        var c=data["c"][step];
        var x=208-(width(dc,weather[c],32)+56)/2;
        symbol(dc,x+21,283,c);
        label(dc,236,286,32,WHITE,weather[c]);
        drop(dc,208-width(dc,decimal(data["p"][step])+" mm / 6 h",29)/2-15,332);
        label(dc,224,332,29,CYAN,decimal(data["p"][step])+" mm / 6 h");
    }
    function drop(dc,x,y) {
        ink(dc,CYAN); dc.setPenWidth(3);
        dc.drawArc(x,y+3,9,Graphics.ARC_CLOCKWISE,150,30);
        dc.drawLine(x-8,y-1,x,y-14); dc.drawLine(x,y-14,x+8,y-1);
        dc.setPenWidth(1);
    }
    function symbol(dc,x,y,c) {
        ink(dc,WHITE); dc.setPenWidth(3);
        if (c==0) { dc.drawCircle(x,y,13); }
        else {
            dc.drawArc(x-12,y,8,Graphics.ARC_CLOCKWISE,270,90);
            dc.drawArc(x,y-7,12,Graphics.ARC_CLOCKWISE,180,0);
            dc.drawArc(x+12,y,8,Graphics.ARC_CLOCKWISE,90,270);
            dc.drawLine(x-12,y+8,x+12,y+8);
            if (c>=4) {
                for (var i=-10;i<=10;i+=10) {
                    if (c==5 || (c==6 && i==0)) { dc.fillCircle(x+i,y+16,2); }
                    else { dc.drawLine(x+i,y+13,x+i-4,y+20); }
                }
            }
        }
        dc.setPenWidth(1);
    }
    function chart(dc) {
        var base=step-step%4;
        var t=data["t"], p=data["p"];
        var min=t[base],max=min,wet=100;
        for (var i=base;i<base+4;i++) {
            min=lesser(min,t[i]); max=greater(max,t[i]); wet=greater(wet,p[i]);
        }
        label(dc,127,116,48,LIME,decimal(t[step])+"°C");
        drop(dc,230,116);
        label(dc,299,116,28,WHITE,decimal(p[step])+" mm");
        var prev=0;
        for (var j=0;j<4;j++) {
            var k=base+j,x=79+j*86,y=222-(t[k]-min)*45/greater(100,max-min);
            var d=info(k);
            if (j>0) {
                ink(dc,LIME); dc.setPenWidth(3); dc.drawLine(x-86,prev,x,y);
            }
            prev=y;
            label(dc,x,y-21,21,WHITE,decimal(t[k])+"°");
            ink(dc,CYAN);
            if (p[k]>0) { var h=greater(2,p[k]*50/wet); dc.fillRectangle(x-24,282-h,48,h); }
            if (step==k) {
                ink(dc,WHITE); dc.setPenWidth(1); dc.drawLine(x,y,x,282);
                dc.fillCircle(x,y,8); ink(dc,0); dc.fillCircle(x,y,5);
                ink(dc,LIME); dc.fillRectangle(x-30,290,60,30);
            } else { ink(dc,LIME); dc.fillCircle(x,y,5); }
            label(dc,x,305,d.min==0 ? 24 : 20,k==step ? 0 : WHITE,d.min==0 ? d.hour.format("%02d") : clock(d));
        }
        dc.setPenWidth(1);
        label(dc,208,342,23,WHITE,dateTag(info(step)));
    }
    function outlook(dc) {
        var first=step/20*5,t=data["t"],lo=[],hi=[],min=99999,max=-99999;
        for (var i=0;i<5;i++) {
            var k=(first+i)*4;
            var a=t[k],b=a;
            for (var j=1;j<4;j++) { a=lesser(a,t[k+j]); b=greater(b,t[k+j]); }
            lo.add(a); hi.add(b);
            min=lesser(min,a); max=greater(max,b);
        }
        label(dc,208,102,24,WHITE,dateTag(info(first*4+1))+" – "+dateTag(info(first*4+17)));
        for (var r=0;r<5;r++) {
            var day=first+r,y=143+37*r,span=greater(100,max-min);
            label(dc,61,y,22,WHITE,days[info(day*4+1).day_of_week]);
            label(dc,107,y,24,WHITE,Math.round(lo[r]/100.0).toNumber()+"°");
            ink(dc,TRACK); dc.fillRoundedRectangle(136,y-5,94,10,5);
            var start=136+86*(lo[r]-min)/span;
            ink(dc,LIME); dc.fillRoundedRectangle(start,y-5,8+86*(hi[r]-lo[r])/span,10,5);
            label(dc,257,y,24,LIME,Math.round(hi[r]/100.0).toNumber()+"°");
            var rain=decimal(data["total"][day])+" mm";
            label(dc,330,y,width(dc,rain,22)>86 ? 18 : 22,CYAN,rain);
        }
        label(dc,208,337,23,WHITE,(first+1)+"–"+(first+5)+" / 15");
    }
}
