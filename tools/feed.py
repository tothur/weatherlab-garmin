"""Build small, stable Connect IQ payloads from WeatherLab core.gz."""
import math
import base64, datetime as dt, gzip, json, struct, sys, unicodedata
from pathlib import Path
from zoneinfo import ZoneInfo
from xml.sax.saxutils import escape


def compact(data):
    return json.dumps(data, ensure_ascii=False, separators=(',', ':'))


def fold(name):
    return ''.join(c for c in unicodedata.normalize('NFKD', name.lower())
                   if not unicodedata.combining(c))


def key(x, y):
    return f'{round(x*100000)}_{round(y*100000)}'


def catalog(cities, grid):
    xml = ['<jsonDataResources>']
    src = ['// Generated from WeatherLab by tools/feed.py.']
    for group, rows in [('Cities', cities), ('Grid', grid)]:
        ids = []
        for i in range(0, len(rows), 100):
            rid = group + str(i)
            ids.append('Rez.JsonData.' + rid)
            xml.append(f'<jsonData id="{rid}">{escape(compact(rows[i:i+100]))}</jsonData>')
        src.append('function get' + group + '() { return [' + ','.join(ids) + ']; }')
    Path('resources/catalog.xml').write_text('\n'.join(xml + ['</jsonDataResources>']))
    Path('source/Catalog.mc').write_text('\n'.join(src) + '\n')


def build(path, generate):
    with gzip.open(path) as f:
        d = json.load(f)
    start = dt.datetime.strptime(d['cycle'], '%Y%m%d%H').replace(tzinfo=dt.timezone.utc)
    assert start.hour == 0 and len(d['days']) == 15
    raw, snow = [base64.b64decode(d[k]) for k in ('series', 'snow')]
    coords = d['coords']
    assert len(raw) == len(coords)*960 and len(snow) == len(coords)*240
    keys = [key(*p) for p in coords]
    assert len(set(keys)) == len(keys)
    cities, grid = [], []
    zones = [set() for _ in coords]
    for name,x,y,tz,country,aliases,node in d['catalog']:
        zones[node].add(tz)
        name = name.removeprefix('Near ')
        cities.append([y,x,keys[node],name,country,tz,fold(name+'|'+aliases)])
    offsets = {}
    for tz in set(c[5] for c in cities):
        changes = []
        for j in range(60):
            local = (start+dt.timedelta(hours=6*(j+1))).astimezone(ZoneInfo(tz))
            offset = int(local.utcoffset().total_seconds()/60)
            if not changes or changes[-1] != offset:
                changes.extend([j,offset])
        offsets[tz] = changes
    regional = {c[5] for c in cities if 41<c[0]<57 and 5<c[1]<29}
    out = Path('site')
    out.mkdir(exist_ok=True)
    for i,(x,y) in enumerate(coords):
        if 7<=x<=27 and 43<=y<=55:
            grid.append([y,x,keys[i]])
            zones[i].update(regional)
        payload = dict(id=keys[i], start=int(start.timestamp()),
                       z={tz:offsets[tz] for tz in sorted(zones[i])},
                       t=[],p=[],c=[],total=[],wind=[],bearing=[],feels=[],
                       lat=y,lon=x-360 if x>180 else x)
        for j in range(60):
            k = i*60+j
            t,p,speed,bearing,cloud,_,dew = struct.unpack_from('<7h',raw,k*16)
            assert speed>=0 and 0<=bearing<=3600
            payload['wind'].append((speed+50)//100)
            payload['bearing'].append(((bearing+5)//10)%360)
            # Steadman shade apparent temperature. Dew point gives vapour
            # pressure in hPa, and 10 m wind is converted from km/h to m/s.
            td = dew/100
            vapour = 6.105*math.exp(17.27*td/(237.7+td))
            payload['feels'].append(round(t+33*vapour-0.7*speed/3.6-400))
            s = struct.unpack_from('<H',snow,k*4)[0]
            assert -11000<t<7000 and 0<=p and 0<=cloud<=10001
            mm = p*p/1e6
            if j%4 == 0:
                rain = 0
            rain += mm
            if j%4 == 3:
                payload['total'].append(round(rain*100))
            condition = 3 if cloud>8700 else 2 if cloud>6000 else 1 if cloud>2000 else 0
            if mm >= .1:
                fraction = s*s/250000/mm
                condition = 7 if s==65535 else 4 if fraction<=.2 else 5 if fraction>=.8 else 6
            payload['t'].append(t)
            payload['p'].append(round(mm*100))
            payload['c'].append(condition)
        body = compact(payload)
        assert len(body.encode()) < 7000
        (out/(keys[i]+'.json')).write_text(body)
    if generate:
        catalog(cities, grid)
    (out/'cycle.json').write_text(compact({'cycle':d['cycle'],'count':len(coords)}))
    print(d['cycle'],len(cities),'places',len(grid),'regional points',len(coords),'files')


if __name__ == '__main__':
    build(sys.argv[1], '--catalog' in sys.argv)
