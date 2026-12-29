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
    return (hundredths<0 && v>0 ? "-" : "")+(v/10)+tr(".",",")+(v%10);
}

(:glance)
function localInfo(data,zone,k) {
    var shifts=data["z"][zone], offset=0;
    for (var i=0;i<shifts.size() && shifts[i]<=k;i+=2) { offset=shifts[i+1]; }
    return Gregorian.utcInfo(new Time.Moment(data["start"]+(k+1)*21600+offset*60),Time.FORMAT_SHORT);
}

class Forecast extends WeatherState {
    var fonts={}, logo;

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
            label(dc,208,175,38,LIME,statusText());
            label(dc,208,236,26,WHITE,tr("START · Location","START · Helyszín"));
            label(dc,208,279,20,MUTED,"WeatherLab · AIFS");
            return;
        }
        if (page==0) { overview(dc); }
        else if (page==1) { chart(dc); }
        else if (page==2) { windPage(dc); }
        else if (page==3) { uvPage(dc); }
        else { outlook(dc); }
        var note=statusText();
        if (Time.now().value()>data["start"]+129600) { note=tr("Old data","Régi adat"); }
        if (away()) {
            var warning=!note.equals("");
            var x=warning ? 259 : 208;
            ink(dc,LIME);
            dc.fillRoundedRectangle(x-44,359,88,32,16);
            label(dc,x,375,22,0,tr("NOW","MOST"));
            if (warning) { label(dc,158,375,19,WHITE,note); }
        } else if (!note.equals("") || browsing) {
            label(dc,208,373,20,LIME,note.equals("") ? tr("‹   Browse   ›","‹   Böngészés   ›") : note);
        } else {
            for (var i=0;i<5;i++) {
                ink(dc,page==i ? LIME : TRACK);
                dc.fillCircle(160+24*i,374,6);
            }
        }
    }
    function info(k) { return localInfo(data,place[5],k); }
    function dateTag(d) { return tr(monthsEN[d.month],monthsHU[d.month])+" "+d.day; }
    function clock(d) { return d.hour.format("%02d")+":"+d.min.format("%02d"); }
    function overview(dc) {
        var d=info(step);
        var day=step<4 ? tr(fullEN[d.day_of_week],fullHU[d.day_of_week]) : dateTag(d);
        label(dc,208,110,32,LIME,day+" · "+clock(d));
        var apparent=feeling && data["feels"]!=null;
        var t=decimal(data[apparent ? "feels" : "t"][step]);
        var size=128;
        while (size>80 && width(dc,t,size)>282) { size-=8; }
        label(dc,178,189,size,WHITE,t);
        label(dc,184+width(dc,t,size)/2+26,166,52,WHITE,"°C");
        var c=data["c"][step];
        if (apparent) { label(dc,208,280,29,LIME,tr("Feels like · shade","Hőérzet · árnyék")); }
        else {
            var x=208-(width(dc,conditionName(c),32)+56)/2;
            symbol(dc,x+21,278,c);
            label(dc,236,280,32,WHITE,conditionName(c));
        }
        var rain=decimal(data["p"][step])+" mm";
        var wind=data["wind"]==null ? "—" : data["wind"][step]+" km/h";
        var sz=width(dc,rain,28)>104 ? 23 : 28;
        drop(dc,142-width(dc,rain,sz)/2-19,326);
        label(dc,142,326,sz,CYAN,rain);
        windMark(dc,289-width(dc,wind,27)/2-24,326);
        label(dc,289,326,27,WHITE,wind);
    }
    function windMark(dc,x,y) {
        ink(dc,WHITE); dc.setPenWidth(3);
        dc.drawLine(x-10,y-5,x+4,y-5);
        dc.drawArc(x+4,y-9,4,Graphics.ARC_COUNTER_CLOCKWISE,270,90);
        dc.drawLine(x-14,y+1,x+12,y+1);
        dc.drawLine(x-7,y+7,x+5,y+7);
        dc.drawArc(x+5,y+11,4,Graphics.ARC_CLOCKWISE,90,270);
        dc.setPenWidth(1);
    }
    function drop(dc,x,y) {
        ink(dc,CYAN); dc.setPenWidth(3);
        dc.drawArc(x,y+3,9,Graphics.ARC_CLOCKWISE,30,-210);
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
        label(dc,208,102,28,LIME,dateTag(info(step))+" · "+clock(info(step)));
        label(dc,127,148,45,WHITE,decimal(t[step])+"°C");
        drop(dc,230,148);
        label(dc,299,148,28,CYAN,decimal(p[step])+" mm");
        var prev=0;
        for (var j=0;j<4;j++) {
            var k=base+j,x=79+j*86,y=232-(t[k]-min)*44/greater(100,max-min);
            var d=info(k);
            if (j>0) {
                ink(dc,LIME); dc.setPenWidth(3); dc.drawLine(x-86,prev,x,y);
            }
            prev=y;

            ink(dc,CYAN);
            if (p[k]>0) { var h=greater(2,p[k]*46/wet); dc.fillRectangle(x-24,282-h,48,h); }
            if (step==k) {
                ink(dc,WHITE); dc.setPenWidth(1); dc.drawLine(x,y,x,282);
                dc.fillCircle(x,y,8); ink(dc,0); dc.fillCircle(x,y,5);
                ink(dc,LIME); dc.fillRectangle(x-30,290,60,30);
            } else { ink(dc,LIME); dc.fillCircle(x,y,5); }
            hourLabel(dc,k,base,x,305);
        }
        dc.setPenWidth(1);
        label(dc,208,342,20,MUTED,tr("Precipitation · 6 h","Csapadék · 6 óra"));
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
        label(dc,208,102,26,LIME,dateTag(info(first*4+1))+" – "+dateTag(info(first*4+17)));
        for (var r=0;r<5;r++) {
            var day=first+r,y=143+37*r,span=greater(100,max-min);
            label(dc,61,y,22,WHITE,(hungarian ? daysHU : daysEN)[info(day*4+1).day_of_week]);
            label(dc,107,y,24,WHITE,Math.round(lo[r]/100.0).toNumber()+"°");
            ink(dc,TRACK); dc.fillRoundedRectangle(136,y-5,94,10,5);
            var start=136+86*(lo[r]-min)/span;
            ink(dc,LIME); dc.fillRoundedRectangle(start,y-5,8+86*(hi[r]-lo[r])/span,10,5);
            label(dc,257,y,24,WHITE,Math.round(hi[r]/100.0).toNumber()+"°");
            var rain=decimal(data["total"][day])+" mm";
            label(dc,330,y,width(dc,rain,22)>86 ? 18 : 22,CYAN,rain);
        }
        label(dc,208,337,23,WHITE,(first+1)+"–"+(first+5)+" / 15");
    }
    function hourLabel(dc,k,base,x,y) {
        var d=info(k);
        var text=d.min==0 ? d.hour.format("%02d") : clock(d);
        var nextDay=d.day!=info(base).day;
        var col=k==step ? 0 : WHITE;
        label(dc,nextDay ? x-8 : x,y,d.min==0 ? 24 : 17,col,text);
        if (nextDay) { label(dc,x+17,y-5,15,col,"+1"); }
    }

    // Meteorological bearings identify the source. Arrows point downwind.
    function arrow(dc,x,y,deg,len) {
        var angle=deg*0.017453293;
        var u=-Math.sin(angle),v=Math.cos(angle);
        var ax=Math.round(len*u).toNumber(),ay=Math.round(len*v).toNumber();
        ink(dc,0xD6B2FF); dc.setPenWidth(len>14 ? 5 : 3);
        dc.drawLine(x-ax,y-ay,x+ax,y+ay);
        for (var i=-1;i<=1;i+=2) {
            var tx=x+Math.round(0.35*ax+i*0.65*ay).toNumber();
            var ty=y+Math.round(0.35*ay-i*0.65*ax).toNumber();
            dc.drawLine(x+ax,y+ay,tx,ty);
        }
        dc.setPenWidth(1);
    }
    function windPage(dc) {
        label(dc,208,101,27,LIME,tr("Wind · ","Szél · ")+dateTag(info(step))+" · "+clock(info(step)));
        if (data["wind"]==null) { label(dc,208,208,28,WHITE,tr("Wind unavailable","Nincs széladat")); return; }
        var w=data["wind"][step],deg=data["bearing"][step];
        var dirs=hungarian ? windsHU : windsEN;
        var dir=dirs[((deg*2+45)/90)%8]+" · "+deg+"°";
        label(dc,159,165,w>99 ? 85 : 103,WHITE,w.toString());
        label(dc,278,162,36,WHITE,"km/h");
        if (w>0) {
            arrow(dc,230-width(dc,dir,30)/2-34,226,deg,18);
            label(dc,230,226,30,WHITE,dir);
        } else { label(dc,208,226,30,WHITE,tr("Calm","Szélcsend")); }
        var base=step-step%4;
        for (var j=0;j<4;j++) {
            var k=base+j,x=94+76*j;
            if (data["wind"][k]>0) { arrow(dc,x,270,data["bearing"][k],11); }
            label(dc,x,302,29,WHITE,data["wind"][k].toString());
            if (step==k) { ink(dc,LIME); dc.fillRectangle(x-30,320,60,28); }
            hourLabel(dc,k,base,x,334);
        }
    }

    function uvPage(dc) {
        var day=env.day;
        label(dc,208,102,28,LIME,tr("UV index · ","UV-index · ")+dateTag(info(step)));
        if (day==null) {
            label(dc,208,203,32,WHITE,env.loading ? tr("Loading…","Betöltés…") : tr("UV unavailable","Nincs UV-adat"));
            label(dc,208,255,22,MUTED,"Open-Meteo");
            return;
        }
        var peak=day["peak"],at=day["at"],values=day["values"];
        var risk=peak<300 ? tr("Low","Alacsony") : peak<600 ? tr("Moderate","Mérsékelt") : peak<800 ? tr("High","Magas") : peak<1100 ? tr("Very high","Nagyon magas") : tr("Extreme","Extrém");
        var col=peak<300 ? LIME : peak<600 ? 0xFFDD45 : peak<800 ? 0xFF993C : peak<1100 ? 0xFF6060 : 0xD6B2FF;
        label(dc,129,156,peak>=1000 ? 64 : 79,WHITE,decimal(peak));
        label(dc,286,155,risk.length()>10 ? 25 : 31,col,risk);
        label(dc,208,207,24,WHITE,peak==0 ? tr("Daily peak","Napi csúcs") : tr("Daily peak · ","Napi csúcs · ")+at.format("%02d")+":00");
        var first=0,last=23;
        while (first<7 && values[first]==0) { first++; }
        while (last>17 && values[last]==0) { last--; }
        var dx=284/(last-first),left=208-dx*(last-first)/2;
        for (var i=first;i<=last;i++) {
            var x=left+(i-first)*dx, h=greater(2,values[i]*46/greater(peak,100));
            ink(dc,values[i]==0 ? TRACK : col);
            dc.fillRoundedRectangle(x-dx/3,278-h,2*dx/3,h,dx/4);
            if (i==at && peak>0) { ink(dc,WHITE); dc.fillCircle(x,278-h,5); }
            if (i%(dx<20 ? 4 : 2)==0) { label(dc,x,296,19,MUTED,i.format("%02d")); }
        }
        label(dc,135,325,22,WHITE,tr("Sunrise ","Kel ")+day["rise"]);
        label(dc,262,325,22,WHITE,tr("Sunset ","Nyugszik ")+day["set"]);
        label(dc,208,349,17,MUTED,env.failed ? tr("Open-Meteo · cached","Open-Meteo · mentett") : "Open-Meteo");
    }
}
