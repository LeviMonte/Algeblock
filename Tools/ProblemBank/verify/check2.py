from check import *
import itertools
def P(t,p,*v): return fn(g1(t,p),*v)
def at(t,p=r'at x = (\S+?)[ ,.?]'): return num(g1(t,p))
# derivatives text
def tang(t,n):
    f=P(t,r'to y = (.*?) at x');x=num(g1(t,r'at x = (\S+) crosses'));return f(x)-d(f,x)*x
R['d1.tangent']=tang
def flat(t,n):
    f=P(t,r'f\(x\) = (.*?)\.$');v=[f(x/2) for x in range(-40,41)];return min(v) if 'minimum' in t else max(v)
R['d1.flat']=flat
def lim(e,x,v='h'): f=fn(e,v);return (f(x+1e-5)+f(x-1e-5))/2
R['d1.limdef']=lambda t,n:lim(g1(t,r'of \[(.*)\]/h\.'),0) if 0 else (lambda f:(f(1e-4)-f(-1e-4))/2e-4)(P(t,r'of \[(.*)\]/h\.','h'))
R['d1.lim0']=lambda t,n:(lambda a,N:d(N,a))(num(g1(t,r'x → (\S+) of')),P(t,r'of \((.*?)\)/\('))
def unk(t,n):
    m=re.search(r'ax² ([+−]) (\d*)x.*x = (\S+) is (\S+)\. ',t);b=int(m[2] or 1)*(1 if m[1]=='+' else -1);return (num(m[4])-b)/(2*num(m[3]))
R['d1.unknown']=unk
def tb(t): return [num(x) for x in re.search(r'f = (\S+), f′ = (\S+), g = (\S+), g′ = (\S+)\. ',t).groups()]
R['d2.prodtable']=lambda t,n:(lambda f,a,g,b:d(lambda x:(f+a*x)*(g+b*x),0))(*tb(t))
R['d2.quottable']=lambda t,n:(lambda f,a,g,b:d(lambda x:(f+a*x)/(g+b*x),0,1e-3))(*tb(t))
def cmp_(t,n):
    m=re.search(r'g\((\d)\) = (\d), g′\(\d\) = (\S+), f′\((\d)\) = (\S+), f′\((\d)\) = (\S+)\. ',t);return num(m[3])*{m[4]:num(m[5]),m[6]:num(m[7])}[m[2]]
R['d2.compose']=cmp_
def mot(t,n):
    s=P(t,r's\(t\) = (.*?) meters','t');z=[x/2 for x in range(0,60) if d(s,x/2-.2)*d(s,x/2+.2)<0 and abs(d(s,x/2))<1e-3];return z[1]
R['d2.motion']=mot
R['d3.inflect']=lambda t,n:(lambda f:-(d2(f,0.))/(d2(f,1.)-d2(f,0.)))(P(t,r'of y = (.*?)\.$'))
def lad(t,n):
    L,r,x=n[:3];y=lambda s:np.sqrt(L*L-(x+r*s)**2);return -d(y,0,1e-5)
R['d3.related']=lad
def cone(t,n):
    k=1 if 'equal to' in t else n[0];r,h=(n[0],n[1]) if 'equal to' in t else (n[1],n[2]);return d(lambda s:k*k*(h+r*s)**3/3,0)
R['d3.relcone']=cone
def fence(t,n):
    L=n[0];p=2+(0 if 'no extra' in t else n[1]);x=np.linspace(0,L/2,20001);return (x*(L-2*x)/p).max()
R['d3.optbox']=fence
def mvt(t,n):
    m=re.search(r'f\(x\) = (.*?) on the interval \[(\S+), (\S+)\]',t);f=fn(m[1]);p,q=num(m[2]),num(m[3]);s=(f(q)-f(p))/(q-p);a,b=d(f,0.),d(f,1.);return (s-a)/(b-a)
R['d3.mvt']=mvt
def lh(t,n):
    m=re.search(r'of \((.*)\)/\((.*?)\)\.$',t);N,D=fn(m[1]),fn(m[2]);f=lambda h:N(h)/D(h);h=2e-3;g=lambda h:(f(h)+f(-h))/2;return (4*g(h/2)-g(h))/3
R['d3.lhop']=lh
def impl(t,n):
    m=re.search(r'^(.*?) = (\S+)\. Find dy/dx at (?:the point )?\((\S+), (\S+)\)',t);f=fn(m[1],'x','y');x,y=num(m[3]),num(m[4]);assert abs(f(x,y)-num(m[2]))<1e-9;return -d(lambda z:f(z,y),x)/d(lambda z:f(x,z),y)
R['d4.implicit']=R['d4.implcub']=impl
def invf(t,n):
    f=P(t,r'f\(x\) = (.*?) is');y=num(g1(t,r'g′\((\S+)\)\.'));x=bis(lambda x:float(f(x))-y,-20,20);return 1/d(f,x)
R['d4.invfn']=invf
def ftc(t,n):
    m=re.search(r'from (\d+) to x(\S) of \((.*?)\) dt\. Find F′\((\d+)\)',t);f=fn(m[3],'t');k=int(SUP[m[2]]);return d(lambda x:quad(f,int(m[1]),x**k),int(m[4]))
R['d4.ftc']=ftc
def ftc2(t,n):
    m=re.search(r'from (\S+) to (\S+) of \((.*?)\) dt\. Find F′\((\d+)\)',t);a,b,f=fn(m[1]),fn(m[2]),fn(m[3],'t');return d(lambda x:quad(f,a(x),b(x)),int(m[4]))
R['d4.ftc2']=ftc2
def par(t,n):
    m=re.search(r'x = (.*?), y = (.*?)\. Find .* at t = (\S+)\.$',t);X,Y=fn(m[1],'t'),fn(m[2],'t');T=num(m[3]);s=lambda u:d(Y,u)/d(X,u);return s(T) if 'd²' not in t else d(s,T)/d(X,T)
R['d4.param']=R['d4.param2']=par
def part(t,n):
    m=re.search(r'f\(x, y\) = (.*?)\. .*at \((\S+), (\S+)\)',t);f=fn(m[1],'x','y');x,y=num(m[2]),num(m[3])
    if 'mixed' in t: return d(lambda a:d(lambda b:f(a,b),y,1e-2),x,1e-2)
    return d(lambda z:f(z,y),x) if '∂f/∂x' in t else d(lambda z:f(x,z),y)
R['d4.partial']=part
def dire(t,n):
    m=re.search(r'f\(x, y\) = (.*?)\. .*at \((\S+), (\S+)\).*⟨(\S+), (\S+)⟩',t);f=fn(m[1],'x','y');x,y,p,q=map(num,m.groups()[1:]);h=sqrt(p*p+q*q);return d(lambda s:f(x+s*p/h,y+s*q/h),0)
R['d4.direct']=dire
def steep(t,n):
    m=re.search(r'T\(x, y\) = (.*?)\. At \((\S+), (\S+)\)',t);f=fn(m[1],'x','y');x,y=num(m[2]),num(m[3]);return math.hypot(d(lambda z:f(z,y),x),d(lambda z:f(x,z),y))
R['d4.steep']=steep
def cmv(t,n):
    a,b,c,e=[num(x) for x in re.search(r'dx/dt = (\S+) and dy/dt = (\S+)\. .*f_x = (\S+) and f_y = (\S+)\. ',t).groups()];return a*c+b*e
R['d4.chainmv']=cmv
def lagr(t,n):
    if 'circle' in t: f=P(t,r'f\(x, y\) = (.*?) on','x','y');r=sqrt(int(g1(t,r'y² = (\d+)')));th=np.linspace(0,2*pi,2000001);return f(r*np.cos(th),r*np.sin(th)).max()
    m=re.search(r'when (\d*)x \+ (\d*)y = (\d+)',t);a,b,S_=int(m[1] or 1),int(m[2] or 1),int(m[3]);x=S_/a/2;xs=np.linspace(0,S_/a,20001);return (xs*(S_-a*xs)/b).max()
R['d4.lagrange']=lagr
def sad(t,n):
    f=P(t,r'f\(x, y\) = (.*?) has','x','y');A=f(1.,0.);C=f(0.,1.);B=f(1.,1.)-A-C;w=np.linalg.eigvalsh([[2*A,B],[B,2*C]]);return 'Saddle point' if w[0]*w[1]<0 else 'Local minimum' if w[0]>0 else 'Local maximum'
R['d4.saddle']=sad
import sympy as sp
_x=sp.symbols('x')
def tay(t,n):
    e=g1(t,r'f\(x\) = (.*?) ?\. Find');N=int(g1(t,r'the (\d)'));s=cv(e).replace('exp','sp.exp');f=eval(s,dict(sp=sp,x=_x));return float(sp.diff(f,_x,N).subs(_x,0))
R['d4.taylor']=tay
# algebra
def lineq(t,n):
    l,r=re.search(r': (.*?) = (.*)$',t).groups();f=lambda x:fn(l)(x)-fn(r)(x);a=f(0.);b=f(1.);return -a/(b-a)
for i in 'a1.lin a1.both a1.dist a1.frac'.split(): R[i]=lineq
def think(t,n):
    m=re.search(r'If (.*?) = (\S+), what is (.*?)\?',t);f=fn(m[1]);x=(num(m[2])-f(0.))/(f(1.)-f(0.));return fn(m[3])(x)
R['a1.think']=think
def ages(t,n): k,N,D=n[2],n[1],n[0];return next(s for s in range(200) if s+D+N==k*(s+N))
R['a1.ages']=ages
R['a1.rate']=lambda t,n:bis(lambda h:h/n[0]+h/n[1]-1,0,1000)
def ineq(t,n): m=re.search(r'with (.*?) > (\S+)\?',t);f=fn(m[1]);return max(x for x in range(-60,61) if f(x)>num(m[2]))
R['a1.ineq']=ineq
def rts(e): 
    f=fn(e);c=f(0.);a=(f(1.)+f(-1.))/2-c;b=(f(1.)-f(-1.))/2;D=sqrt(max(0,b*b-4*a*c));return sorted([(-b-D)/2/a,(-b+D)/2/a])
R['a2.factor']=lambda t,n:rts(g1(t,r'of (.*?) = 0'))[1]
R['a2.factor2']=lambda t,n:[r for r in rts(g1(t,r'of (.*?) = 0')) if abs(r-round(r))>1e-9][0]
R['a2.disc']=lambda t,n:(lambda a,b:b*b/4/a)(int(g1(t,r'equation (\d*)x²') or 1),int(g1(t,r'\+ (\d+)x')))
R['a2.quadform']=lambda t,n:rts(g1(t,r'of (.*?) = 0'))[1 if 'larger' in t else 0]
def vie(t,n):
    r,s=rts(g1(t,r'of (.*?) = 0'));return r*r+s*s if 'r² + s²' in t else 1/r+1/s if '1/r' in t else (r-s)**2
R['a2.vieta']=vie
def sysv(t):
    m=re.search(r'^(?:The system )?(.*?) = (\S+?) and (.*?) = (\S+?)\. ',t);f,g=fn(m[1],'x','y'),fn(m[3],'x','y');return np.linalg.solve([[f(1,0),f(0,1)],[g(1,0),g(0,1)]],[num(m[2]),num(m[4])])
R['a2.sys']=lambda t,n:sysv(t)[0 if t.endswith('Find x.') else 1]
R['a2.sysexpr']=lambda t,n:(lambda v,k:k*(v[0]+v[1]))(sysv(t),int(g1(t,r'Find (\d+)x')))
def nos(t,n):
    m=re.search(r'system (.*?) = (\S+), kx ([+−]) (\d*)y = (\S+) have',t);f=fn(m[1],'x','y');b2=(1 if m[3]=='+' else -1)*int(m[4] or 1);k=f(1,0)*b2/f(0,1);assert abs(num(m[5])-num(m[2])*b2/f(0,1))>1e-9;return k
R['a2.nosol']=nos
def absv(t,n):
    m=re.search(r'(?:solutions?) of (.*?) = (\S+)\.',t);f=fn(m[1]);z=[x for x in range(-60,61) if abs(f(x)-num(m[2]))<1e-9];assert len(z)==2;return min(z) if 'smaller' in t else z[0]*z[1]
R['a2.absv']=absv
def rem(t,n): m=re.search(r'when (.*?) is divided by x(.*?)\.',t);return fn(m[1])(-num(m[2].replace(' ','')))
R['a2.remainder']=rem
def lgd(t,n): m=re.search(r'base (\d+) of (1/)?(\d+)',t);return (-1 if m[2] else 1)*log(int(m[3]))/log(int(m[1]))
R['a3.logdef']=lgd
R['a3.logsolve']=lambda t,n:bis(lambda x:log(x)/log(n[0])+log(x-n[2])/log(n[0])-n[3],n[2]+1e-12,1e5)
def lex(t,n):
    m=re.search(r'log\(x\) = (\S+) and log\(y\) = (\S+) \(.*log\(x(\S+?)·y(\S*?)/b(\S*?)\)',t);S_=lambda s:int(''.join(SUP[c] for c in s) or 1);return S_(m[3])*num(m[1])+S_(m[4])*num(m[2])-S_(m[5])
R['a3.logexpand']=lex
def exq(t,n):
    m=re.search(r': (\d+)\^\((.*?)\) = (\d+)\^\((.*?)\)$',t);f=lambda x:fn(m[2])(x)*log(int(m[1]))-fn(m[4])(x)*log(int(m[3]));return -f(0.)/(f(1.)-f(0.))
R['a3.expeq']=exq
def exqd(t,n):
    m=re.search(r': (\d+)ˣ ([+−]) (\d+)·(\d+)ˣ − (\d+) = 0',t);f=lambda x:int(m[1])**x+(1 if m[2]=='+' else -1)*int(m[3])*int(m[4])**x-int(m[5]);z=[x for x in range(-3,12) if f(x)==0];assert len(z)==1;return z[0]
R['a3.expquad']=exqd
def gro(t,n):
    k=n[1] if 'shrinks' in t else n[0];p=n[2] if 'shrinks' in t else n[1];a,b=n[-2:];return p*abs(log(b/a))/log(k)
R['a3.growth']=gro
def sq(t,n):
    f=P(t,r'Write (.*?) in the');h=-(f(1.)-f(-1.))/2/((f(1.)+f(-1.))-2*f(0.));return h if 'What is h' in t else f(h)
R['a3.square']=sq
def cir(t,n):
    f=P(t,r'circle (.*?) = 0','x','y');h=-(f(1.,0.)-f(-1.,0.))/4;k=-(f(0.,1.)-f(0.,-1.))/4;return sqrt(-f(h,k))
R['a3.circle']=cir
def mins(t,n):
    f=P(t,r'value of (.*?), over','x','y');X,Y=np.meshgrid(np.arange(-12,13),np.arange(-12,13));return f(X,Y).min()
R['a3.minsum']=mins
def fin(t,n):
    m=re.search(r'f\(x\) = (.*?)\. Find f⁻¹\((\S+)\)\.',t);f=fn(m[1]);y=num(m[2]);z=[x for x in range(-12,13) if cv_ok(f,x) and abs(f(x)-y)<1e-9];assert len(z)==1;return z[0]
def cv_ok(f,x):
    try: f(x);return True
    except ZeroDivisionError: return False
R['a3.inverse']=fin
def rat(t,n):
    m=re.search(r': (.*?) = (.*)$',t);f,g=fn(m[1]),fn(m[2]);z=[x for x in range(-20,21) if cv_ok(f,x) and abs(f(x)-g(x))<1e-9];assert len(z)==1;return z[0]
R['a3.ratsimp']=rat
def ari(t,n):
    N=n[0];a,b=[num(x) for x in re.search(r'sequence (\S+), (\S+),',t).groups()];return sum(a+(b-a)*i for i in range(N))
R['a4.arith']=ari
R['a4.geo']=lambda t,n:(lambda a,r:float((a*r**np.arange(3000)).sum()))(n[0],float(F(g1(t,r'ratio (\S+?)\. ').replace('−','-'))))
def gf(t,n):
    i,a,j,b=[num(x) for x in re.search(r'term (\d+) is (\S+) and term (\d+) is (\S+)\. ',t).groups()];q=b/a;k=j-i;r=math.copysign(abs(q)**(1/k),q);return a/r**(i-1)
R['a4.geofind']=gf
def tele(t,n):
    D=n[0];a=n[1];l=n[-1];return sum(D/(x*(x+D)) for x in range(a,l,D))
R['a4.tele']=tele
def rec(t,n):
    m=re.search(r'a₁ = (\S+) and aₙ₊₁ = (−?\d*)aₙ(.*?)\. Find term number (\d+)',t);a=num(m[1]);r=-1 if m[2]=='−' else num(m[2]);c=num(m[3].replace(' ','')) if m[3] else 0
    for _ in range(int(m[4])-1): a=r*a+c
    return a
R['a4.recur']=rec
def cnt(t,n):
    if 'club' in t: return comb(n[0],n[2])*comb(n[1],n[3])
    if 'refuse' in t: return sum(1 for c in itertools.combinations(range(n[0]),n[1]) if not(0 in c and 1 in c))
    def w(s,k): return 1 if k==1 else sum(w(s-i,k-1) for i in range(s+1))
    return w(n[0],n[1])
R['a4.count']=cnt
def bino(t,n):
    m=re.search(r'of (x\S*) in \((.*?)\)(\S)\.',t);k=int(''.join(SUP[c] for c in m[1][1:]) or 1);f=fn(m[2]);b=f(0);a=f(1)-b;p=[1]
    for _ in range(int(SUP[m[3]])): p=np.convolve(p,[b,a])
    return p[k]
R['a4.binom']=bino
def cpx(t,n):
    zs=[eval(re.sub(r'(\d*)i',lambda m:(m[1] or '1')+'j',z.replace('−','-').replace(' ',''))) for z in re.findall(r'\(([^()]*i)\)',t)][:2];z,w=zs;return (z*w).real if 'real part' in t else (z/w).imag if 'Find q' in t else abs(z*w)**2
R['a4.complex']=cpx
def modd(t,n): a,N=n[0],n[1];return pow(a,N,10 if 'last digit' in t else n[2])
R['a4.mod']=modd
def dv(t,n):
    N=n[0];D=[k for k in range(1,N+1) if N%k==0] if N<3000 else sum(([k,N//k] if k*k!=N else [k] for k in range(1,int(N**.5)+1) if N%k==0),[]);return sum(1 for k in D if (' odd ' in t and k%2) or(' even ' in t and k%2==0) or(' odd ' not in t and ' even ' not in t))
R['a4.divs']=dv
def feq(t,n):
    m=re.search(r'f\(x\) \+ (\d+)·f\((\d+) − x\) = (.*?)\. Find f\((\S+)\)\.',t);a,c,x=int(m[1]),int(m[2]),num(m[4]);g=fn(m[3]);return np.linalg.solve([[1,a],[a,1]],[g(x),g(c-x)])[0]
R['a4.funceq']=feq
R['a4.amgm']=lambda t,n:P(t,r'value of (.*?)\.$')(np.exp(np.linspace(-6,8,2000001))).min()
def cub(t,n):
    f=P(t,r'(?:cubic|roots of) (.*?)(?: has| are)');r=[x for x in range(-7,8) if f(x)==0];assert len(r)==3
    if 'squares' in t: return sum(x*x for x in r)
    a,b=[num(x) for x in re.search(r'are (\S+) and (\S+)\. ',t).groups()];r.remove(a);r.remove(b);return r[0]
R['a4.polyroots']=cub
# SAT
R['s1.pct']=lambda t,n:n[1]*100/n[0]
R['s1.pctchg']=lambda t,n:n[0]*(1+(1 if 'goes up' in t else -1)*n[1]/100)*(1-n[2]/100)
R['s1.pctof']=lambda t,n:(n[1]-n[0])/n[0]*100
R['s1.mean']=lambda t,n:n[2 if 0 else 3]*(n[0]+1)-n[0]*n[1]
R['s1.meanrem']=lambda t,n:n[0]*n[1]-(n[0]-1)*n[2]
R['s1.median']=lambda t,n:(lambda v:sorted(sorted(v)[:-1]+[max(v)+n[5]])[2])(n[:5])
R['s1.area']=lambda t,n:n[0]*n[1]**(2 if 'triangle' in t else 3)
def pyt(t,n):
    if 'legs' in t: return n[0]+n[1]+math.hypot(n[0],n[1])
    o=sqrt(n[0]**2-n[1]**2);return o*n[1]/2 if 'triangle' in t else 2*(o+n[1])
R['s1.pyth']=pyt
R['s1.angles']=lambda t,n:180*(n[0]-2)-n[1]*(n[0]-1) if 'polygon' in t else 180-n[0]-(180-n[1])
R['s1.ratio']=lambda t,n:n[1]*n[2]/(abs(n[0]-n[1]) if 'more' in t else n[0]+n[1])
def slp(t,n): a,b,c,e,x=[num(v) for v in re.search(r'\((\S+), (\S+)\) and \((\S+), (\S+)\)\. .*\((\S+), y\)',t).groups()];return b+(e-b)/(c-a)*(x-a)
R['s2.slope']=slp
def prp(t,n): f=P(t,r'to (.*?) = ','x','y');s=-f(1,0)/f(0,1);return s if 'parallel' in t else -1/s
R['s2.perp']=prp
R['s2.interp']=lambda t,n:n[0]+(n[2]-n[0])/(n[3]-n[1])*(n[4]-n[1])
def fnc(t,n):
    f=P(t,r'^f\(x\) = (.*?)(?: and g|\. F)')
    if 'g(x)' in t: return f(P(t,r'g\(x\) = (.*?)\. ')(num(g1(t,r'f\(g\((\S+?)\)\)'))))
    a,b=[num(x) for x in re.search(r'Find f\((\S+)\) − f\((\S+)\)',t).groups()];return f(a)-f(b)
R['s2.func']=fnc
def shf(t,n):
    m=re.search(r'point \((\S+), (\S+)\) is.*new point on y = (\d*)f\(x(.*?)\)(.*?)\. What',t);z=lambda s:num(s.replace(' ','')) if s else 0;return num(m[1])-z(m[4]) if 'x-coord' in t else num(m[2])*int(m[3] or 1)+z(m[5])
R['s2.shift']=shf
def ver(t,n):
    p,y,q,_y,r=[num(v) for v in re.search(r'\((\S+), (\S+)\) and \((\S+), (\S+)\), .*x = (\S+)\. ',t).groups()]
    a,b,c=np.linalg.solve([[p*p,p,1],[q*q,q,1],[r*r,r,1]],[y,y,0]);return -b/a-r
R['s2.vertex']=ver
R['s2.prob']=lambda t,n:n[0]/(n[0]+n[1]) if 'the juniors.' in t else n[0]/(n[0]+n[2])
R['s2.circle']=lambda t,n:(2*n[0] if 'arc' in t else n[0]**2)*n[1]/360
R['s2.units']=lambda t,n:n[0]/3.6*n[1]
def xp(t,n):
    m=re.search(r'\(x(\S+?)·x(\S+?)\)(\S+?) / x(\S*?) = xⁿ',t);S_=lambda s:int(''.join(SUP[c] for c in s) or 1);return (S_(m[1])+S_(m[2]))*S_(m[3])-S_(m[4])
R['s3.expo']=xp
R['s3.fracexp']=lambda t,n:num(g1(t,r'Evaluate (.*?)\.$'))
def xg(t,n): m=re.search(r'If (\d)ˣ = (\d), what is \d\^\((.*?)\)',t);return int(m[1])**fn(m[3])(log(int(m[2]))/log(int(m[1])))
R['s3.expgiven']=xg
R['s3.growth']=lambda t,n:n[0]*n[1]**(n[3]/n[2])
def qln(t,n):
    m=re.search(r'line y = (.*?) \+ k touches the parabola y = (.*?) at',t);f=lambda x:fn(m[2])(x)-fn(m[1])(x);return min(f(x) for x in range(-30,31))
R['s3.quadline']=qln
def eqv(t,n):
    m=re.search(r'^\((.*?)\)\((.*?)\) =',t);f=lambda x:fn(m[1])(x)*fn(m[2])(x);return f(1) if 'p + q' in t else (f(1)-f(-1))/2
R['s3.equiv']=eqv
def trg(t,n): m=re.search(r'sin\(\((.*?)\)°\) = cos\(\((.*?)\)°\)|sin\((.*?)°\) = cos\((.*?)°\)',t);f=fn(m[1] or m[3]);g=fn(m[2] or m[4]);return next(x for x in range(1,60) if f(x)+g(x)==90 and 0<f(x)<90)
R['s3.trig']=trg
R['s3.simtri']=lambda t,n:n[2]*n[1]/n[0] if 'parallel' in t else n[2]*(n[1]/n[0])**2
R['s3.wavg']=lambda t,n:(n[0]*n[1]+n[2]*n[3])/(n[0]+n[2])
def sdd(t,n): v=np.array([n[0]-n[1],n[0]+n[1]])*n[2]+(1 if 'added' in t else -1)*n[3];return v.std() if 'new standard' in t else v.mean()
R['s3.sddesign']=sdd
def spm(t,n):
    m=re.search(r'system (.*?) = (\S+), px \+ qy = (\S+) has',t);f=fn(m[1],'x','y');k=num(m[3])/num(m[2]);p,q=k*f(1,0),k*f(0,1);return p+q if 'p + q' in t else p*q
R['s4.param']=spm
def ssl(t,n): r=rts(g1(t,r'solutions of (.*?) = 0'));return sum(r) if 'sum' in t else r[0]*r[1]
R['s4.sumsol']=ssl
def ceq(t,n):
    if 'tangent segment' in t: return n[0]**2-n[1]**2
    a,b,c,e=[num(v) for v in re.search(r'\((\S+), (\S+)\) and passes through \((\S+), (\S+)\)',t).groups()];return -(c-a)/(e-b)
R['s4.circeq']=ceq
def nls(t,n):
    m=re.search(r'y = (.*?) and y = (.*?) meet',t);f,g=fn(m[1]),fn(m[2]);z=[x for x in range(-10,11) if abs(f(x)-g(x))<1e-9];assert len(z)==2;return g(z[0])+g(z[1]) if 'sum' in t else z[0]*z[1]
R['s4.nonlinsys']=nls
R['s4.absfn']=lambda t,n:float(np.maximum(0,P(t,r'y = (.*?) and the')(np.linspace(-40,40,80001))).sum()*.001)
def cps(t,n):
    m=re.search(r'f\(x\) = (.*?) and f\(g\(x\)\) = (.*?)\. Find g\((\S+)\)\.',t);f,h=fn(m[1]),fn(m[2]);y=h(num(m[3]));return (y-f(0.))/(f(1.)-f(0.))
R['s4.compose']=cps
R['s4.pctmix']=lambda t,n:bis(lambda x:(n[0]*x+n[2]*n[1])/(x+n[1])-n[3],0,1e6)
R['s4.pctrev']=lambda t,n:(100/(100-n[1])-1)*100
R['s4.volume']=lambda t,n:n[0]*n[1]**2*(n[2] if 'height is multiplied' in t else 1/n[2])
def radn(t,n): m=re.search(r'of (−?\d+)·(sin|cos|tan)\((.*?)\)(.*?)\.$',t);return num(m[1])*float(NS[m[2]](num(m[3])))+(num(m[4].replace(' ','')) if m[4] else 0)
R['s4.radian']=radn
def ins(t,n):
    if 'inscribed' in t: return 180-n[0]
    return 2*(180-n[0]-n[1])
R['s4.inscribed']=ins
R['s4.expmodel']=lambda t,n:n[1]**(n[-1]/ (1 if 'every 1 hour.' in t else n[2]))
R['s4.sample']=lambda t,n:'Sleep and grades are linked in this city, but the cause is unknown' if 'survey' in t[:60] else 'The app caused higher scores among people like these volunteers' if 'volunteers' in t[:40] else 'Surveying more randomly chosen voters'

def generic(o):
    t,lo,hi=o['t'],o['lo'],o['hi']
    if o['c']=='Integral':
        f=fn(re.sub(r'\s*dx$','',t[1:].strip()).replace(' dx',''));a,b=num(lo),num(hi)
        if b==inf:
            if 'e^' in t: return quad(f,0,60,40)
            return quad(lambda u:f(1/u)/u**2,1e-300,1/a)
        if '⌊' in t or '|x' in t: return quad(f,a,b,int(round((b-a)*6)))
        if 'ln(x) dx' in t and a==0: return quad(lambda u:f(u**8)*8*u**7,0,1,6)
        if '√(' in t and ('− x²' in t): R_=sqrt(int(g1(t,r'√\((\d+)')));return quad(lambda u:f(R_*np.sin(u))*R_*np.cos(u),asin(a/R_),asin(min(1,b/R_)),4)
        if a==0 and ('√' in t): return quad(lambda u:f(u*u)*2*u,0,sqrt(b),12)
        return quad(f,a,b,8)
    e=t[len('f(x) = '):];x=num(lo.replace('x = ',''));second=' — ' in e;e=e.split(' — ')[0];f=fn(e)
    h=1e-3
    if second: return d2(f,x)
    return d(f,x,min(h,abs(1-abs(x))/50) if 'arcs' in e or 'arcc' in e else h)
def val(a): return float(F(a.replace('−','-')))
if __name__=='__main__':
    from collections import Counter,defaultdict
    ok=Counter();bad=defaultdict(list);miss=Counter();step=int(sys.argv[1]) if len(sys.argv)>1 else 1;par_=int(sys.argv[2]) if len(sys.argv)>2 else 0;mod=int(sys.argv[3]) if len(sys.argv)>3 else 1
    np.seterr(all='ignore')
    for i,l in enumerate(open('../out/bank.jsonl')):
        if i%step or (i//step)%mod!=par_: continue
        o=json.loads(l);k=o['id']
        n=[int(x) for x in re.findall(r'[0-9]+',o['t'])]
        try:
            if o['c'] in('Integral','Derivative'): v=generic(o)
            elif k in R: v=R[k](o['t'],n)
            else: miss[k]+=1;continue
            good=(v==o['a']) if 'o' in o else abs(float(v)-val(o['a']))<=1e-6*max(1,abs(val(o['a'])))*(10 if step else 1)
        except Exception as ex: good=False;v=repr(ex)[:120]
        if good: ok[k]+=1
        else: bad[k].append((o['t'],o['lo'],o['hi'],o['a'],str(v)))
    print('OK',sum(ok.values()),'types',len(ok),'BAD',sum(map(len,bad.values())),'MISSING',dict(miss))
    for k,v in bad.items(): print('✗',k,len(v),'of',len(v)+ok[k],v[0])
