from check2 import *
from collections import defaultdict
allow=re.compile(r'^[\d\s·×+\-−/().√⁰¹²³⁴⁵⁶⁷⁸⁹⁻½⅓⅔π]+$')
unit=re.compile(r'\s*(rad/s²|rad/s|m/s²|m/s|N·s|kg·m²|kg·m/s|N·cm|V/m|T/s|A/s|N/C|N/m|g/min|km/s|cm/s|m/min|μC|μJ|μF|mJ|mT|mH|kg|km|cm|Hz|min|years|hours|days|juniors|students|physics students|°|[NJVACWmsLKg%])\s*(per 100)?$')
bad=defaultdict(list);tot=0
def ev(x):
    x=unit.sub('',x.strip()).strip().rstrip('.');x=x.replace('½','(1/2)').replace('⅓','(1/3)').replace('⅔','(2/3)')
    if not x or not re.search(r'\d',x) or not allow.match(x): return None
    try: return float(eval(cv(x),dict(NS)))
    except Exception: return None
np.seterr(all='ignore')
for l in open('../out/bank.jsonl'):
    o=json.loads(l)
    for ln in o['e'].split('\n'):
        for part in re.split(r'[;:→,]| and ',ln):
            seg=part.split('=')
            vs=[ev(x) for x in seg]
            for i in range(len(vs)-1):
                if vs[i] is not None and vs[i+1] is not None:
                    tot+=1
                    if abs(vs[i]-vs[i+1])>1e-6*max(1,abs(vs[i])): bad[o['id']].append((ln,vs[i],vs[i+1]))
    # last line should carry the answer
    if 'o' not in o and o['a'] not in o['e'].replace('(',' ').replace(')',' ') : bad['NOANS '+o['id']].append((o['t'][:90],o['e'],o['a']))
print('checked',tot)
for k,v in bad.items(): print(k,len(v),v[0])
