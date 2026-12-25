from check2 import *
from collections import defaultdict,Counter
np.seterr(all='ignore');bad=defaultdict(list);ok=Counter();X=np.array([.31,.77,1.23])
def same(f,g): 
    a,b=f(X),g(X);a=np.broadcast_to(a,3);b=np.broadcast_to(b,3);m=np.isfinite(a)&np.isfinite(b);return m.any() and np.allclose(a[m],b[m],rtol=1e-5,atol=1e-6)
for l in open('../out/bank.jsonl'):
    o=json.loads(l);t=o['t'];k=o['id']
    try:
        if o['c']=='Derivative':
            f=fn(t[7:].split(' — ')[0]);df=lambda x:d(f,x)
            for s in o['e'].split('\n'):
                m=re.search(r'f′(?:\(x\))? = (.*?)$',s)
                if m and 'x' in m[1] and '…' not in m[1]:
                    e=m[1].split(' = ')[0]
                    if '[' in e: e=e.replace('[','(').replace(']',')')
                    (ok.update([k]) if same(df,fn(e)) else bad[k].append((t,s)))
                m=re.search(r'f″ = (.*?)$',s)
                if m and 'x' in m[1]: (ok.update([k]) if same(lambda x:d2(f,x),fn(m[1])) else bad[k].append((t,s)))
        elif o['c']=='Integral':
            m=re.search(r'Antiderivative: (.*?)$',o['e'],re.M)
            if m and 'of ' not in o['e'].split('\n')[0][:20]:
                F_=fn(m[1]);f=fn(re.sub(r'\s*dx$','',t[2:]));(ok.update([k]) if same(lambda x:d(F_,x),f) else bad[k].append((t,m[1])))
        elif k in('p3.vint','p3.aint','p3.xint','p3.vmax'): pass
    except Exception as ex: bad['ERR '+k].append((t,o['e'][:150],repr(ex)[:80]))
print(sum(ok.values()),dict(ok))
for k,v in bad.items(): print(k,len(v),v[0])
