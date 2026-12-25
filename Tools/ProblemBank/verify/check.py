from lib import *
R={}
def reg(ids):
    def w(f):
        for i in ids.split(): R[i]=f
        return f
    return w
def beta(t):
    m=re.search(r'I = (\S+ )?mr²',t); return float(F(m[1].strip())) if m[1] else 1.0
def S(t): # signed numbers: minus directly attached to digit and not a spaced binary minus
    return [float(x.replace('−','-')) for x in re.findall(r'(?<![\dA-Za-z])−?\d+(?:\.\d+)?',t)]
def Qf(t): return [float(F(x.replace('−','-'))) for x in re.findall(r'−?\d+(?:/\d+)?',t)]
# ---- physics expert
R['p4.roll']=lambda t,n:(1+beta(t))*int(g1(t,r'at (\d+) m/s'))**2/20
R['p4.rollslick']=lambda t,n:int(g1(t,r'height (\d+)'))/(1+beta(t))
R['p4.atwood']=lambda t,n:(n[0]-n[1])*10/(n[0]+n[1]+n[2]/2)
def spool(t,n):
    mk=int(g1(t,r'mass (\d+)'));b=beta(t); A=np.array([[mk,1],[b*mk,-1]]);a,T=np.linalg.solve(A,[mk*10,0]); return T
R['p4.spool']=spool
R['p4.rodstick']=lambda t,n:(n[2]*n[3]*n[1])/(n[2]*n[1]**2+n[0]*n[1]**2/3)
R['p4.carousel']=lambda t,n:(lambda p,M,Rr,w,r:(M/2*Rr**2+p*Rr**2)*w/(M/2*Rr**2+p*r*r))(*n[:5])
R['p4.torquet']=lambda t,n:quad(fn(g1(t,r'τ\(t\) = (.*?) N'),'t'),0,int(g1(t,r't = (\d+) s')))/n[0]
def loop(t,n):
    m=n[0];q=Qf(g1(t,r'height (\S+) m'))[0];Rr=int(g1(t,r'radius (\d+)'));v2=20*(q-2*Rr);return m*v2/Rr-10*m
R['p4.loop']=loop
R['p4.imp']=lambda t,n:n[1]+quad(fn(g1(t,r'F\(t\) = (.*?) N'),'t'),0,int(g1(t,r't = (\d+) s')))/n[0]
R['p4.workx']=lambda t,n:sqrt(2*quad(fn(g1(t,r'F\(x\) = (.*?) N')),0,int(g1(t,r'moving at x = (\d+)')))/n[0])
def dragd(t,n):
    b=g1(t,r'F = −(\d*)v');b=int(b or 1);m,v=n[0],n[1];y=rk(lambda s,y:np.array([y[1],-b/m*y[1]]),[0,v],0,40*m/b,4000);return y[0]
R['p4.dragdist']=lambda t,n:n[0]*n[1]/int(g1(t,r'F = −(\d*)v') or 1)
R['p4.terminal']=lambda t,n:10-int(g1(t,r'F = (\d*)v²') or 1)*int(g1(t,r'falls at (\d+)'))**2/n[0]
R['p4.uforce']=lambda t,n:-d(fn(g1(t,r'U\(x\) = (.*?) J')),num(g1(t,r'at x = (\S+) m')))/n[0]
def uequil(t,n):
    U=fn(g1(t,r'U\(x\) = (.*?) J'));best=[x for x in range(-12,13) if abs(d(U,x))<1e-4 and d2(U,x)>0];assert len(best)==1;return best[0]
R['p4.uequil']=uequil
def smallosc(t,n):
    U=fn(g1(t,r'U\(x\) = (.*?) J'));x=[x for x in range(1,9) if abs(d(U,x))<1e-4][0];return sqrt(d2(U,x)/n[0])
R['p4.smallosc']=smallosc
R['p4.springcatch']=lambda t,n:(lambda v2,M:v2*sqrt(M/n[3]))(n[0]*n[1]/(n[0]+n[2]),n[0]+n[2])
R['p4.physpend']=lambda t,n:(lambda L:2*L/3 if 'rod' in t else 2*L if 'hoop' in t else 1.5*L if 'disk' in t else 1.4*L)(int(g1(t,r'(\d+) cm')))
def kep(t,n):
    T=n[0]; r=n[1] if 'times as large' in t else n[1]/n[2]; return T*r**1.5
R['p4.kepler']=kep
R['p4.ellipse']=lambda t,n:n[0]*n[1]/n[2]
R['p4.cmrod']=lambda t,n:(lambda f,L:quad(lambda x:x*f(x),0,L)/quad(f,0,L))(fn(g1(t,r'λ\(x\) = (.*?) kg')),int(g1(t,r'to x = (\d+)')))
R['p4.irod']=lambda t,n:quad(lambda x:x*x*fn(g1(t,r'λ\(x\) = (.*?) kg'))(x),0,int(g1(t,r'to x = (\d+)')))
R['p4.stack']=lambda t,n:float('0.'+g1(t,r'is 0\.(\d)'))*10*(n[0]+n[1])
R['p4.stacktop']=lambda t,n:(lambda f:f/n[1]*(n[0]+n[1]))(float('0.'+g1(t,r'is 0\.(\d)'))*10*n[0])
R['p4.rocket']=lambda t,n:n[1]*n[2]/n[0]-10
def race(t,n):
    B={'a solid sphere':.4,'a solid disk':.5,'a hollow spherical shell':2/3,'a thin hoop':1,'a frictionless sliding block':0};return min((k for k in B if k in t),key=B.get)
R['p4.race']=race
R['p4.limit']=lambda t,n:f'(m₁ − m₂)g/(m₁ + m₂ + {n[0]//2})'
def dim(t,n):
    w=t.rstrip('.')[-1]; A={'waves on a string':dict(p=.5,q=-.5),'spring osc':dict(p=.5,q=-.5),'power needed':dict(p=1,q=1,s=3),'drag force':dict(p=1,q=1,s=2),'planet':dict(p=1.5,q=-.5),'Escape':dict(p=.5,q=-.5),'droplet':dict(p=.5,q=-.5,s=-1.5)}
    return [v[w] for k,v in A.items() if k in t][0]
R['p4.dim']=dim
R['p4.spotE']=lambda t,n:'Line 2'
R['p4.insphere']=lambda t,n:n[1]*n[2]/n[0] if n[2]<n[0] else n[1]*(n[0]/n[2])**2
R['p4.rhor']=lambda t,n:4*quad(lambda r:fn(g1(t,r'ρ\(r\) = (.*?) μC'),'r')(r)*r*r,0,n[0])
R['p4.flux']=lambda t,n:n[0]/(6 if 'a single face' in t else 24 if 'do not' in t else 8 if 'corner' in t else 2 if 'one face' in t else 4)
def vgrad(t,n):
    f=fn(g1(t,r'V\(x, y\) = (.*?) volts'),'x','y');x,y=[num(a) for a in re.search(r'point \((.*?), (.*?)\)',t).groups()]
    return -d(lambda z:f(z,y),x) if 'Eₓ' in t else -d(lambda z:f(x,z),y)
R['p4.vgrad']=vgrad
R['p4.dielectric']=lambda t,n:n[0]*n[1] if 'stays connected' in t else n[0]/n[1]
R['p4.capshare']=lambda t,n:n[0]*n[1]/(n[0]+n[2])
R['p4.rcstart']=lambda t,n:n[0]/(n[1]+n[2]) if 'long time' in t else n[0]/n[1]
R['p4.rcheat']=lambda t,n:n[0]*n[1]**2-.5*n[0]*n[1]**2
R['p4.rl']=lambda t,n:(n[0]-n[3]*n[1])/n[2]
R['p4.lc']=lambda t,n:n[2]/sqrt(n[3]/n[1])
R['p4.twoloop']=lambda t,n:(lambda s:s[0]+s[1])(np.linalg.solve([[n[1]+n[4],n[4]],[n[4],n[3]+n[4]]],[n[0],n[2]]))
def wz(t,n):
    D,a,b=n[:3]
    if 'the same' in t: return bis(lambda x:a/x-b/(D-x),1e-9,D-1e-9)
    return bis(lambda x:a/x-b/(x-D),D+1e-9,1e7) if a>b else bis(lambda x:a/x-b/(x+D),1e-9,1e7)
R['p4.wirezero']=wz
R['p4.cyclo']=lambda t,n:n[0]*sqrt(n[1]/(1 if 'the same charge' in t else n[2]))
R['p4.rails']=lambda t,n:n[3]*n[0]*(n[3]*n[0]*n[1]/n[2])
R['p4.bt']=lambda t,n:abs((1 if 'single' in t else n[0])*int(g1(t,r'area (\d+)'))*d(fn(g1(t,r'B\(t\) = (.*?) T'),'t'),int(g1(t,r'at t = (\d+)'))))
R['p4.qflow']=lambda t,n:n[0]*n[1]*(n[3]+(n[4] if 'reverses' in t else 0))/n[2]
R['p4.falloop']=lambda t,n:n[1]*10*n[2]/(n[3]*n[0])**2
R['p4.ampwire']=lambda t,n:n[1]*n[2]/n[0] if n[2]<n[0] else n[1]*n[0]/n[2]
R['p4.solscale']=lambda t,n:n[0]*n[1]**2*(int(g1(t,r'turns, (\d+) times the l')) if 0 else 1)*(1 if 'same radius' in t else int(g1(t,r'and (\d+) times the radius'))**2)/(1 if 'same length' in t else int(g1(t,r'turns, (\d+) times')))
def lenz(t,n):
    into='into the page' in t;grow='stronger' in t;return 'Counterclockwise' if into==grow else 'Clockwise'
R['p4.lenz']=lenz
def pch(t,n):
    m=re.search(r'is (\d+) m from a charge of (\S+) nC and (\d+) m from a charge of (\S+) nC',t);return 9*num(m[2])/int(m[1])+9*num(m[4])/int(m[3])
R['p4.pcharge']=pch
# ---- physics basic
R['p1.fma']=lambda t,n:(n[1]-n[2])/n[0]
R['p1.masscmp']=lambda t,n:n[0]*n[2]/n[1]
R['p1.tension2']=lambda t,n:n[1]*n[2]/(n[0]+n[1])
R['p1.weight']=lambda t,n:n[0]/10*n[2]
R['p1.vat']=lambda t,n:n[0]+(1 if 'speeds up' in t else -1)*n[1]*n[2]
R['p1.dist']=lambda t,n:quad(lambda s:n[0]+n[1]*s,0,n[2])
R['p1.stop']=lambda t,n:n[0]*n[1]**2
R['p1.drop']=lambda t,n:.5*10*n[0]**2-n[1]
R['p1.avgspeed']=lambda t,n:(n[0]+n[2])/(n[0]/n[1]+n[2]/n[3])
R['p1.ke']=lambda t,n:.5*n[0]*n[1]**2
R['p1.mom']=lambda t,n:n[0]*n[1]/(n[0]+n[2])
R['p1.density']=lambda t,n:n[0]*n[1]/1000
R['p1.ohm']=lambda t,n:n[2]*n[1]/(n[0]+n[1])
R['p1.graph']=lambda t,n:n[1]*(.5*n[2]+n[3]+.5*n[5])
# ---- intermediate
R['p2.workfric']=lambda t,n:sqrt(2*(n[2]-n[3])*n[1]/n[0])
R['p2.workangle']=lambda t,n:(n[1]*cos(pi/3)-int(g1(t,r'Friction is (\d+)')))*n[0]
R['p2.incline']=lambda t,n:sqrt(n[0]**2+20*n[1])
R['p2.power']=lambda t,n:n[0]*10*n[1]/n[2]/100
R['p2.explode']=lambda t,n:n[0]*n[1]/n[2]
R['p2.impulse']=lambda t,n:n[0]*(n[1]+n[2])/float(g1(t,r'for (0\.\d+) s'))/100
def keloss(t,n):
    a,v,b=n[:3];w=a*v/(a+b);return 1-(a+b)*w*w/(a*v*v)
R['p2.keloss']=keloss
R['p2.circ']=lambda t,n:n[0]*n[2]**2/n[1]
R['p2.liftscale']=lambda t,n:n[0]*(10+(1 if 'pointing up' in t else -1)*n[1])
R['p2.hlaunch']=lambda t,n:n[1]*sqrt(n[0]/5)
R['p2.spring']=lambda t,n:quad(lambda x:n[0]*x,n[1],n[2])
R['p2.parallel']=lambda t,n:n[0]/n[1]+n[0]/n[2]
R['p2.gscale']=lambda t,n:n[0]*n[1]/(1 if 'same radius' in t else n[2]**2)
R['p2.buoy']=lambda t,n:n[0]*(n[1]-1)*10
R['p2.standing']=lambda t,n:n[1]/(2*n[0]/n[2])
R['p2.friccoef']=lambda t,n:n[1]**2/(2*float('0.'+g1(t,r'is 0\.(\d)'))*10)
# ---- advanced
V=lambda t:fn(g1(t,r'v\(t\) = (.*?) m/s'),'t'); T_=lambda t:int(g1(t,r'to t = (\d+)'))
R['p3.vint']=lambda t,n:quad(V(t),0,T_(t))
def total(t,n):
    v=V(t);T=T_(t);z=bis(lambda x:float(v(x)),-1e-9,T);return abs(quad(v,0,z))+abs(quad(v,z,T))
R['p3.total']=total
R['p3.aint']=lambda t,n:num(g1(t,r'v\(0\) = (\S+)'))+quad(fn(g1(t,r'a\(t\) = (.*?) m'),'t'),0,int(g1(t,r'Find v\((\d+)\)')))
def xint(t,n):
    a=fn(g1(t,r'a\(t\) = (.*?) m'),'t');T=int(g1(t,r'at t = (\d+)'));return num(g1(t,r'x\(0\) = (\S+)'))+num(g1(t,r'v\(0\) = (\S+)'))*T+quad(lambda s:a(s)*(T-s),0,T)
R['p3.xint']=xint
def vmax(t,n):
    a=fn(g1(t,r'a\(t\) = (.*?) m'),'t');return quad(a,0,bis(lambda x:float(a(x)),0,100))
R['p3.vmax']=vmax
def proj(t,n):
    v=n[0];sn=float(F(g1(t,r'sinθ = (\d+/\d+)')));cs=sqrt(1-sn*sn)
    return v*cs if 'very top' in t else (v*sn)**2/20 if 'high does it rise' in t else v*cs*2*v*sn/10 if 'How far' in t else cs
R['p3.projpeak']=proj
def inc(t,n):
    s,c=[float(F(x)) for x in re.search(r'sinθ = (\S+) and cosθ = (\d+/\d+)',t).groups()];mu=float(F(g1(t,r'friction is (\d+(?:/\d+)?)')));return 10*s+(1 if 'up (after' in t else -1)*mu*10*c
R['p3.incfric']=inc
R['p3.bank']=lambda t,n:n[2]**2/(10*n[0]/n[1])
def pend(t,n):
    c=float(F(g1(t,r'cosθ = (\d+(?:/\d+)?)')));m,L=n[0],n[1];v2=2*10*L*(1-c);return m*10+m*v2/L
R['p3.pendT']=pend
def elas(t,n):
    a,v,b=n[:3];v1,v2=np.linalg.solve([[a,b],[-1,1]],[a*v,v]);return v1 if 'with sign' in t else v2
R['p3.elastic']=elas
R['p3.balance']=lambda t,n:(n[0]*10*n[1]/2+n[2]*10*n[3])/n[1]
R['p3.shm']=lambda t,n:n[2]*sqrt(n[1]/n[0])
R['p3.shmpart']=lambda t,n:n[0]*(1-(n[2]/n[1])**2)
R['p3.atwoodinc']=lambda t,n:(10*n[3]-10*n[0]*n[1]/n[2])/(n[0]+n[3])
R['p3.atwood']=lambda t,n:np.linalg.solve([[n[0],1],[n[1],-1]],[10*n[0],-10*n[1]])[1]
R['p3.springfric']=lambda t,n:.5*n[0]*n[1]**2/n[2]
R['p3.powert']=lambda t,n:n[0]*d(V(t),int(g1(t,r'at t = (\d+)')))*V(t)(int(g1(t,r'at t = (\d+)')))
def scale(t,n):
    a,b=n[0],n[1]
    if 'kinetic' in t or 'in a spring' in t:return a*b*b
    if 'gravitational' in t:return a/b**2
    if 'period' in t:return sqrt(a/b)
    return a*a/b
R['p3.scale']=scale
def fbd(t,n):
    return 'Gravity and the normal force' if 'puck' in t else 'Only gravity' if 'halfway' in t else '10 m/s² downward' if 'highest' in t else 'Static friction from the road' if 'curve' in t else 'Both feel the same size force'
R['p3.fbdtrap']=fbd
R['p3.cmmove']=lambda t,n:n[0]*n[2]/(n[0]+n[1])
R['p3.reverse']=lambda t,n:bis(lambda v:n[0]+v*n[1]-5*n[1]**2,-1,1000)
# ---- integrals text
R['i1.net']=lambda t,n:quad(fn(g1(t,r'line y = (.*?) makes')),0,int(g1(t,r'and x = (\d+)')))
def comb_(t,n):
    p,q=[num(x) for x in re.findall(r'dx = (−?\d+)',t)];k=g1(t,r'of (−?\d*)f\(x\) dx\.');k=num(k+'1') if k in('','−') else num(k);return k*(p-q)
R['i1.combine']=comb_
R['i1.findk']=lambda t,n:bis(lambda b:quad(fn(g1(t,r'∫₀\^b (.*?) dx')),0,b)-int(g1(t,r'dx = (\d+)')),0,1000)
def upto(t): return int(g1(t,r'∫₀\^(\d+)'))
R['i2.log']=lambda t,n:exp(quad(fn(g1(t,r'∫₀\^\d+ (.*?) dx')),0,upto(t),4))
def between(t,n):
    m=re.search(r'between y = (.*?) and y = (.*?)\.$|between y = (.*?) and y = (.*?)\.',t);f,g=fn(m[1] or m[3]),fn(m[2] or m[4]);h=lambda x:f(x)-g(x)
    c=h(0.);a=(h(1.)+h(-1.))/2-c;b=(h(1.)-h(-1.))/2;D=sqrt(b*b-4*a*c);p,q=sorted([(-b-D)/2/a,(-b+D)/2/a]);return abs(quad(h,p,q))
R['i2.between']=between
R['i2.avg']=lambda t,n:(lambda h:quad(fn(g1(t,r'f\(x\) = (.*?) on')),0,h)/h)(int(g1(t,r'to (\d+)\.')))
R['i2.acc']=lambda t,n:n[0]+quad(lambda s:fn(g1(t,r'enters at (.*?) L'),'t')(s)-int(g1(t,r'leaves at (\d+)')),0,int(g1(t,r'after (\d+)')))
def trs(t,n):
    if t.startswith('∫₀'): lo,hi,e=0,upto(t),g1(t,r'∫₀\^\d+ (.*?) dx')
    else: m=re.search(r'from (\S+) to (\S+) of (.*?) dx',t);lo,hi,e=num(m[1]),num(m[2]),m[3]
    f=fn(e);A=max(abs(lo),hi)
    if '+ ' in e and '√' not in e: return quad(f,lo,hi,8)/pi
    return quad(lambda u:f(A*np.sin(u))*A*np.cos(u),asin(lo/A),asin(hi/A),4)/pi
R['i3.trigsub']=trs
def disk(t,n):
    if 'between' in t: return (n[0]**2-n[1]**2)*n[3]
    f=fn(g1(t,r'under y = (.*?) from'));return quad(lambda x:f(x)**2,0,int(g1(t,r'to x = (\d+)')))
R['i3.disk']=disk
R['i3.shell']=lambda t,n:2*quad(lambda x:x*fn(g1(t,r'under y = (.*?) from'))(x),0,int(g1(t,r'to x = (\d+)')))
def inv(t,n):
    f=fn(g1(t,r'f\(x\) = (.*?), which'));Y=upto(t);T=round(bis(lambda x:float(f(x))-Y,0,10),9);return quad(lambda x:x*d(f,x),0,T)
R['i3.inverse']=inv
def arc(t,n):
    e=g1(t,r'curve y = (.*?) from');k=1 if '/' not in e else int(g1(e,r'x/(\d+)'));f=fn(e);a,b=[int(x) for x in re.search(r'x = (\d+) to x = (\d+)',t).groups()]
    # x=k u^2 smooths the root at 0
    A,B=sqrt(a/k),sqrt(b/k);g=lambda u:(2/3)*k*u**3;return quad(lambda u:np.sqrt((2*k*u)**2+(2*k*u*u)**2),A,B,4) if abs(f(k*1.7**2)-g(1.7))<1e-9 else -1
R['i3.arclen']=arc
def ssq(t,n):
    m=re.search(r'to (\d*)π of (.*?) dx',t);return quad(fn(m[2]),0,int(m[1] or 1)*pi,40)/pi
R['i3.sinsq']=ssq
R['i3.spot']=lambda t,n:'The function blows up at x = 0, inside the interval'
R['i4.ibptrig']=lambda t,n:quad(fn(g1(t,r'of (.*?) dx')),0,pi,6)/pi
def tab(t,n):
    # cubic Hermite-like polynomial with the given values and integral
    a,fa,b,fb=[num(x) for x in re.search(r'f\((\S+?)\) = (\S+?), f\((\S+?)\) = (\S+?),',t).groups()];s=num(g1(t,r'dx = (−?\d+)'))
    M=[[1,a,a*a],[1,b,b*b],[b-a,(b*b-a*a)/2,(b**3-a**3)/3]];c=np.linalg.solve(M,[fa,fb,s]);return quad(lambda x:x*(c[1]+2*c[2]*x),a,b)
R['i4.ibptable']=tab
def pfc(t,n):
    m=re.match(r'\((.*?)\)/\(\((x.*?)\)\((x.*?)\)\)',t);N,a,b=fn(m[1]),fn(m[2]),fn(m[3]);xs=[.37,.71]
    A=np.linalg.solve([[1/a(x),1/b(x)] for x in xs],[N(x)/a(x)/b(x) for x in xs]);return A[0] if t.endswith('Find A.') else A[1]
R['i4.pfcoef']=pfc
def pfl(t,n):
    m=re.search(r'from (\d+) to (\d+) of (.*?) dx',t);return exp(quad(fn(m[3]),int(m[1]),int(m[2]),4))
R['i4.pflog']=pfl
def dbl(f,a,b,ylo,yhi):
    return quad(lambda X:np.array([quad(lambda y:f(x,y),ylo(x),yhi(x)) for x in X]),a,b)
def rect(t,n):
    m=re.search(r'∫₀\^(\d+) ∫₀\^(\d+) \((.*?)\) dy dx',t);return dbl(fn(m[3],'x','y'),0,int(m[1]),lambda x:0,lambda x:int(m[2]))
R['i4.dblrect']=rect
def tri(t,n):
    m=re.search(r'\((\d+), 0\) and \(\d+, (\d+)\)\. .*integral of (.*?) over',t);a,h=int(m[1]),int(m[2]);return dbl(fn(m[3],'x','y'),0,a,lambda x:0,lambda x:h*x/a)
R['i4.dbltri']=tri
def swap(t,n):
    if 'e^(x²)' in t:
        a=int(g1(t,r'∫₀\^(\d+)'));c=int(g1(t,r'of (\d*)e') or 1); # region integral ∫0^a c x e^{x²}
        k=int(g1(t,r'= (\d*)\(e') or 1); 
        if a>5: return a*a if c==2*k else -1
        return log(quad(lambda x:c*x*np.exp(x*x),0,a,8)/k+1)
    if '√y' in t: m=re.search(r'∫₀\^(\d+) ∫ from √y to (\d+) of (\d+)',t);return quad(lambda s:2*s*int(m[3])*(int(m[2])-s),0,sqrt(int(m[1])))
    e=fn(g1(t,r'to 1 of (.*?) dx dy'));return quad(lambda x:x*e(x),0,1)
R['i4.swap']=swap
def polar(t,n):
    e=g1(t,r'Integrate (.*?) over');f=fn(e.replace('(x² + y²)','(r²)'),'r');nums=[int(x) for x in re.findall(r'\d+',t.split('over')[1])]
    lo,hi=(0,nums[0]) if 'disk' in t else (nums[0],nums[1]);an=1 if 'upper half' in t else .5 if 'quadrant' in t else 2;return an*quad(lambda r:f(r)*r,sqrt(lo),sqrt(hi))
R['i4.polar']=polar
R['i4.triple']=lambda t,n:(lambda a,b,c,k:quad(lambda x:k*.5*b*c*(1-x/a)**2,0,a))(n[0],n[1],n[2],n[4])
def jac(t,n):
    m=re.search(r'x = (.*?), y = (.*?) sends.*u ≤ (\d+), 0 ≤ v ≤ (\d+)',t);X,Y=fn(m[1],'u','v'),fn(m[2],'u','v');p,q=int(m[3]),int(m[4]);P=[(X(u,v),Y(u,v)) for u,v in((0,0),(p,0),(p,q),(0,q))]
    return abs(sum(P[i][0]*P[(i+1)%4][1]-P[(i+1)%4][0]*P[i][1] for i in range(4)))/2
R['i4.jacobian']=jac
def green(t,n):
    m=re.search(r'⟨(.*?), (.*?)⟩',t);p=m[1].split(' + e')[0];q=m[2].split(' + sin')[0];P,Q=fn(p,'y'),fn(q,'x')
    def seg(A,B): return quad(lambda s:P(A[1]+(B[1]-A[1])*s)*(B[0]-A[0])+Q(A[0]+(B[0]-A[0])*s)*(B[1]-A[1]),0,1)
    if 'rectangle' in t: a,b=[int(x) for x in re.search(r'x ≤ (\d+), 0 ≤ y ≤ (\d+)',t).groups()];V=[(0,0),(a,0),(a,b),(0,b)];return sum(seg(V[i],V[(i+1)%4]) for i in range(4))
    if 'ellipse' in t: a,b=[sqrt(int(x)) for x in re.search(r'x²/(\d+) \+ y²/(\d+)',t).groups()];return quad(lambda s:P(b*np.sin(s))*(-a*np.sin(s))+Q(a*np.cos(s))*b*np.cos(s),0,2*pi)/pi
    a,b=int(g1(t,r'\(([1-9]\d*), 0\)')),int(g1(t,r'\(0, (\d+)\)\.$'));V=[(0,0),(0,b),(a,0)];return sum(seg(V[i],V[(i+1)%3]) for i in range(3))
R['i4.greens']=green
def cons(t,n):
    m=re.search(r'⟨(.*?), (.*?)⟩.*from \((\S+), (\S+)\) to \((\S+), (\S+)\)\.',t);P,Q=fn(m[1],'x','y'),fn(m[2],'x','y');a,b,c,e=map(num,m.groups()[2:])
    X=lambda s:a+(c-a)*s+np.sin(pi*s);Y=lambda s:b+(e-b)*s*s;return quad(lambda s:P(X(s),Y(s))*(c-a+pi*np.cos(pi*s))+Q(X(s),Y(s))*(e-b)*2*s,0,1)
R['i4.conserv']=cons
def dive(t,n):
    m=re.search(r'⟨(−?\d*)x \+ y², (−?\d*)y \+ z², (−?\d*)z \+ x²⟩',t);k=sum(num(x+'1') if x in('','−') else num(x) for x in m.groups())
    if 'box' in t: a,b,c=[int(x) for x in re.search(r'x ≤ (\d+), 0 ≤ y ≤ (\d+), 0 ≤ z ≤ (\d+)',t).groups()];return k*a*b*c
    return k*4/3*int(g1(t,r'z² = (\d+)'))**1.5
R['i4.divergence']=dive
def ode1(t,n):
    e=g1(t,r'dy/dx = (.*?)(?: for|, y)');a,y0=int(g1(t,r'y\((\d+)\) = ')),int(g1(t,r'y\(\d+\) = (\d+)'));b=int(g1(t,r'Find y\((\d+)\)'));f=fn(e,'x','y');return rk(lambda x,y:np.array([f(x,y[0])]),[y0],a,b,300)[0]
R['i4.sepode']=ode1
def ode2(t,n):
    m=re.search(r'y′ \+ (\d*)y/x = (.*?) for.*y\(1\) = (\S+)\. Find y\((\d+)\)',t);k=int(m[1] or 1);f=fn(m[2]);return rk(lambda x,y:f(x)-k*y/x,[num(m[3])],1,int(m[4]),300)[0]
R['i4.linode']=ode2
def char(t,n):
    m=re.search(r'y″ ([+−]) (\d+)y′ ([+−]) (\d+)y = 0 with y\(0\) = (\S+) and y′\(0\) = (\S+)\. .*Ae\^\((.*?)\) \+ Be\^\((.*?)\)',t)
    sg=lambda c:1 if c=='+' else -1;p,q=sg(m[1])*int(m[2]),sg(m[3])*int(m[4]);r,s=fn(m[7])(1),fn(m[8])(1);assert r*r+p*r+q==0==s*s+p*s+q;return np.linalg.solve([[1,1],[r,s]],[num(m[5]),num(m[6])])[1]
R['i4.charode']=char
def logi(t,n):
    r=float('0.'+g1(t,r'= 0\.(\d)'));K=int(g1(t,r'P/(\d+)'));P=np.linspace(0,K,4001);y=r*P*(1-P/K);return P[y.argmax()] if 'At what' in t else y.max()
R['i4.logistic']=logi
def eul(t,n):
    m=re.search(r'estimate y\((\d+)\) if y′ = (.*?) and y\((\d+)\) = (\S+)\.',t);f=fn(m[2],'x','y');x,y=int(m[3]),num(m[4])
    while x<int(m[1]): y+=f(x,y);x+=1
    return y
R['i4.euler']=eul
def mix(t,n):
    c,Vv,r,s=n[:4]
    if 'very long' in t: return rk(lambda x,y:c*r-r*y/Vv,[s],0,30*Vv/r,2000)[0]
    return c*r-r*s/Vv
R['i4.mixing']=mix
def ser(t,n):
    m=re.search(r'n = (\d) to ∞\) (\d*)·?(n·)?\((\S+?)\)ⁿ',t); k=int(m[2] or 1);x=float(F(m[4]));i=np.arange(int(m[1]),4000);return float((k*(i if 'n·(' in t else 1)*x**i).sum())
R['i4.series']=ser
def rad(t,n):
    m=re.search(r'∑ n\S*?·(?:(\d+)ⁿ)?\(.*?\)ⁿ(?:/(\d+)ⁿ)?\.',t);return int(m[2] or 1)/int(m[1] or 1)
R['i4.radius']=rad
def tool(t,n): return 'Divergence theorem' if 'cube' in t else "Green's theorem" if '∮(e' in t else 'Fundamental theorem for line integrals' if 'spiral' in t else 'Switch to polar coordinates' if 'disk' in t else 'It is zero, with no computation'
R['i4.surface']=tool
