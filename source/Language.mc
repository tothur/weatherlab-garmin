import Toybox.System;
using Toybox.Application.Storage as Preferences;

// Automatic, English or Hungarian. Share the preference with the glance.
(:glance)
var hungarian=false;

(:glance)
function useHungarian(choice,systemLanguage) {
    return choice==2 || (choice==0 && systemLanguage==System.LANGUAGE_HUN);
}

(:glance)
function languageChoice() {
    var choice=Preferences.getValue("language");
    return choice==null ? 0 : choice;
}

(:glance)
function loadLanguage() {
    hungarian=useHungarian(languageChoice(),System.getDeviceSettings().systemLanguage);
}

(:glance)
function tr(en,hu) { return hungarian ? hu : en; }

(:glance)
const conditionsEN=["Clear","Partly cloudy","Cloudy","Overcast","Rain","Snow","Rain and snow","Precipitation"];
(:glance)
const conditionsHU=["Derült","Gyengén felhős","Felhős","Borult","Eső","Havazás","Havas eső","Csapadék"];

(:glance)
function conditionName(code) { return hungarian ? conditionsHU[code] : conditionsEN[code]; }

const daysEN=["","Sun","Mon","Tue","Wed","Thu","Fri","Sat"];
const daysHU=["","V","H","K","Sze","Cs","P","Szo"];
const fullEN=["","Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"];
const fullHU=["","Vasárnap","Hétfő","Kedd","Szerda","Csütörtök","Péntek","Szombat"];
const monthsEN=["","JAN","FEB","MAR","APR","MAY","JUN","JUL","AUG","SEP","OCT","NOV","DEC"];
const monthsHU=["","JAN","FEB","MÁR","ÁPR","MÁJ","JÚN","JÚL","AUG","SZE","OKT","NOV","DEC"];
const windsEN=["North","Northeast","East","Southeast","South","Southwest","West","Northwest"];
const windsHU=["Északi","Északkeleti","Keleti","Délkeleti","Déli","Délnyugati","Nyugati","Északnyugati"];

function languageName(choice) {
    return choice==0 ? tr("Watch setting","Óra nyelve") : choice==1 ? "English" : "Magyar";
}
