from check2 import *
import math
def f1(t,p): return float(g1(t,p).replace('−','-'))
Z=lambda s: num(s)
K9=9.0
def sheets(t,n):
    a,b=n[0],n[1];sb=-1 if 'sheet B (negative)' in t else 1
    # A at 0, B at 1. field along +x
    x=.5 if 'between them' in t else 2; return abs(a*(1 if x>0 else -1)+sb*b*(1 if x>1 else -1))
R['p4.sheets']=sheets
R['p4.linecharge']=lambda t,n:n[1]*n[0]/n[2]
def shell(t,n):
    q=f1(t,r'^An? (\S+) nC');S=f1(t,r'net charge of (\S+) nC');return -q if 'inner' in t else S+q
R['p4.shell']=shell
def arcv(t,n):
    q=f1(t,r'carr(?:ies|ying) (\S+) nC');r=f1(t,r'radius (\d+) m')
    if 'ring' in t:
        x=f1(t,r'axis, (\d+) m');th=np.linspace(0,2*pi,2001)[:-1];return (K9*q/2000/np.sqrt((r*np.cos(th))**2+(r*np.sin(th))**2+x*x)).sum()
    return K9*q/r
R['p4.arcv']=arcv
def rodf(t,n): 
    L,q,a=n[0],n[1],n[2];return quad(lambda x:K9*q/L/x**2,a,a+L,20)
R['p4.rodfield']=rodf
R['p4.biot']=lambda t,n:n[1]*n[0]/n[3]*n[2]/360
def lt(t,n):
    N=n[0];s=f1(t,r'sides of (\d+) cm')/100;I=f1(t,r'carries (\d+) A');B=f1(t,r'uniform (0\.\d) T');th=f1(t,r'makes a (\d+)°');return N*I*s*s*B*sin(math.radians(th))
R['p4.looptorque']=lt
def rct(t,n):
    c=n[0];r=f1(t,r'(\d+) kΩ');m=re.search(r'1/e([⁰¹²³⁴⁵⁶⁷⁸⁹]*) of',t)[1];k=int(''.join(SUP[x] for x in m) or 1)
    tau=r*1e3*c*1e-6;return 1000*bis(lambda x:exp(-x/tau)-exp(-k),0,20*tau)
R['p4.rctau']=rct
def rlt(t,n):
    V,r,L=n[:3]
    if 'time constant' in t: return L/r
    i=f1(t,r'reaches (\d+) A');return (V-i*r)/(L/1000)
R['p4.rltau']=rlt
def wp(t,n):
    k=[int(x[1]) if x[1] else 1 for x in re.finditer(r'is (?:multiplied by (\d+)|kept the same)',t)];assert len(k)==3;return n[0]*k[0]*k[1]/k[2]
R['p4.wirepair']=wp
def fw(t,n):
    L=n[0];mk=f1(t,r'mass of (\d+) g')/1000;B=f1(t,r'horizontal (0\.\d) T');return mk*(10+(10 if 'accelerate' in t else 0))/(B*L)
R['p4.floatwire']=fw
def ie(t,n):
    if 'goes from' in t: return .5*n[0]*(n[2]**2-n[1]**2)
    return .5*n[0]*n[1]**2
R['p4.indenergy']=ie
def par(t,n):
    if 'rod' in t: M,L,d_=n[:3];return quad(lambda x:M/L*(x-d_)**2,-L/2,L/2)
    M,Rr,d_=n[:3];r=(GX+1)*Rr/2;th=(np.arange(64)+.5)*2*pi/64
    return sum((GW*Rr/2*r*(M/(pi*Rr**2))*((r*cos(a)-d_)**2+(r*sin(a))**2)).sum()*2*pi/64 for a in th)
R['p4.parallel']=par
R['p4.orbitE']=lambda t,n:n[0] if 'free it' in t else -2*n[0] if 'potential' in t else n[0]-n[0]/n[1]
def esc(t,n):
    M=1 if 'same mass' in t else f1(t,r'has (\d+) times the mass');Rr=1 if 'same radius' in t else f1(t,r'and (\d+) times the radius');return n[0]*sqrt(M/Rr)
R['p4.escape']=esc
def coast(t,n):
    M,v=n[:2];b=f1(t,r'F = −(\d+)v') if re.search(r'F = −\d+v',t) else 1;m=re.search(r'/e([⁰¹²³⁴⁵⁶⁷⁸⁹]*) m/s',t)[1];k=int(''.join(SUP[x] for x in m) or 1);return bis(lambda x:exp(-b*x/M)-exp(-k),0,60*M/b)
R['p4.coast']=coast
def clutch(t,n):
    a,w,b=n[:3];f=a*w/(a+b);return 1-(a+b)*f*f/(a*w*w) if 'fraction' in t else f
R['p4.clutch']=clutch
# ODEs, solved numerically from the printed equation
def pq(t,rhs=False):
    m=re.search(r'(\d*)y″(?: ([+−]) (\d*)y′)?(?: ([+−]) (\d*)y)? = ',t);sg=lambda c:1 if c=='+' else -1
    return int(m[1] or 1),(sg(m[2])*int(m[3] or 1) if m[2] else 0),(sg(m[4])*int(m[5] or 1) if m[4] else 0)
def rep(t,n):
    _,p,q=pq(t);y0=f1(t,r'y\(0\) = (\S+)');v0=f1(t,r'y′\(0\) = (\S+)\.')
    # scale out growth: u=y e^{px/2}: u''=(p²/4-q)u ; repeated root → u linear
    assert p*p==4*q; k=v0+p/2*y0; return -y0/k
R['i4.repeated']=rep
def charode(t,n):
    _,p,q=pq(t);y0=f1(t,r'y\(0\) = (\S+)');v0=f1(t,r'y′\(0\) = (\S+)\.');return rk(lambda x,y:np.array([y[1],-p*y[1]-q*y[0]]),[y0,v0],0,log(2),400)[0]
R['i4.charode']=charode
def cplx(t,n):
    _,p,q=pq(t);r=np.roots([1,p,q])[0];return abs(r.imag) if 'full swings' in t else r.real
R['i4.complex']=cplx
def und(t,n):
    _,p,q=pq(t);m=re.search(r' = (\S*?)e\^\((\S*?)x\) has the form',t);c={'':1,'−':-1}.get(m[1]) or Z(m[1]);k={'':1,'−':-1}.get(m[2]) or Z(m[2]);return c/(k*k+p*k+q)
R['i4.undet']=und
R['i4.reson']=lambda t,n:(lambda a:sqrt(a[2]/a[0]))(pq(t))
def lap(t,n):
    e=g1(t,r'f\(t\) = (.*?)\. Find');s=f1(t,r'Find F\((\d+)\)');f=fn(re.sub(r't([²³]?)e\^',r't\1·e^',e.replace('(t)','(1t)').replace('(−t)','(−1t)')),'t');return quad(lambda u:f(u)*np.exp(-s*u),0,80,200)
R['i4.laplace']=lap
def syst(t,n):
    m=re.search(r'x′ = (.*?) and y′ = (.*?)\. After',t);A=[]
    for e in m.groups(): h=fn(e,'x','y');A.append([h(1.,0.),h(0.,1.)])
    return max(np.linalg.eigvals(np.array(A,float)).real)
R['i4.system']=syst
def stokes(t,n):
    m=re.search(r'F = ⟨(.*?)z, (.*?)x, (.*?)y⟩',t);c=[{'':1,'−':-1}.get(x) or Z(x) for x in m.groups()];Rr=f1(t,r'radius (\d+)');nn=np.array([float(F(x)) for x in g1(t,r'normal is ⟨(.*?)⟩').split(', ')])
    u=np.cross(nn,[1,0,0] if abs(nn[0])<.9 else [0,1,0]);u/=np.linalg.norm(u);v=np.cross(nn,u);th=(np.arange(64)+.5)*2*pi/64
    P=Rr*(np.outer(np.cos(th),u)+np.outer(np.sin(th),v))+np.array([1.,2.,3.]);T=Rr*(np.outer(-np.sin(th),u)+np.outer(np.cos(th),v));Fv=np.stack([c[0]*P[:,2],c[1]*P[:,0],c[2]*P[:,1]],1);return (Fv*T).sum()*2*pi/64/pi
R['i4.stokes']=stokes
def tilt(t,n):
    f=fn(g1(t,r'plane z = (.*?) that'),'x','y');gx,gy=f(1.,0.)-f(0.,0.),f(0.,1.)-f(0.,0.);A=n[-2]*n[-1]/2 if 0 else None
    if 'triangle' in t: w=f1(t,r'\((\d+), 0\) and');l=f1(t,r'\(0, (\d+)\)\.');A=w*l/2
    else: A=f1(t,r'x ≤ (\d+)')*f1(t,r'y ≤ (\d+)')
    return A*np.linalg.norm(np.cross([1,0,gx],[0,1,gy]))
R['i4.tilt']=tilt
def cyl(t,n):
    if 'over the disk' in t: k=int(g1(t,r'z = (\d*)\(') or 1);Rr=sqrt(f1(t,r'≤ (\d+)\.'));return 2*quad(lambda r:k*r*r*r,0,Rr)
    H=f1(t,r'z = (\d+) −');k=int(g1(t,r'− (\d*)\(') or 1);return 2*quad(lambda r:(H-k*r*r)*r,0,sqrt(H/k))
R['i4.cyl']=cyl
def sph(t,n):
    Rr=sqrt(f1(t,r'z² ≤ (\d+)'));m=re.search(r'density (\d*)(√?)\(x² \+ y² \+ z²\)(\S*?)\. ',t);k=int(m[1] or 1);p=1 if m[2] else {'':2,'^(3/2)':3,'²':4}[m[3]];return 4*quad(lambda r:k*r**p*r*r,0,Rr)
R['i4.sph']=sph
# schools
def tab(t,n):
    a,b,c,e=n[:4]
    return a/(a+b) if 'the juniors play' in t else a/(a+c) if 'play a sport are juniors' in t else e/(a+b+c+e) if "seniors who don't" in t else (c+e)/(a+b+c+e)
R['s1.table']=tab
def model(t,n):
    v=g1(t,r'for (\w) \w+\?$');a,b=n[:2];return f'C = {a} + {b}{v}'
R['s1.model']=model
def meaning(t,n):
    z=n[2]==n[0];a=['liters in the tank at the start','dollars on the card at the start','pages in the book at the start'];b=['liters leaving each minute','dollars each ride costs','pages read each hour'];i=0 if 'tank' in t else 1 if 'card' in t else 2;return 'The '+(a if z else b)[i]
R['s2.meaning']=meaning
R['s2.sysword']=lambda t,n:np.linalg.solve([[1,1],[n[2],n[3]]],[n[0],n[1]])[0]
def form(t,n):
    e=g1(t,r'parabola (y = .*?) can be');c=fn(e[4:]);C0=c(0.);B=(c(1.)-c(-1.))/2;r=sorted(np.roots([1,B,C0]).real)
    w='x-i' if 'x-intercepts' in t else 'low' if 'lowest' in t else 'y'
    s=lambda z:f"{'−' if z<0 else '+'} {abs(int(round(z)))}"
    if w=='y': return e
    if w=='low': h=-B/2;return f'y = (x {s(-h)})² {s(c(h))}'
    return f'y = (x {s(-r[0])})(x {s(-r[1])})'
R['s3.form']=form
def lint(t,n):
    P_=[(Z(a),Z(b)) for a,b in re.findall(r'x = (\S+): f\(x\) = (\S+)',t)];x=[p[0] for p in P_];y=[p[1] for p in P_];a,b=np.polyfit(x,y,1);m=re.search(r'What is f\((\d+)\)',t);return a*int(m[1])+b if m else b
R['s3.lintable']=lint
def ident(t,n):
    if 'What is k' in t:
        m=re.search(r'^\((.*?)\)\(.*?k\) = (.*?) for',t);return fn(m[2])(0.)/fn(m[1])(0.)
    m=re.search(r'^\((.*?)\)\((.*?)\) =',t);return fn(m[1])(1.)*fn(m[2])(1.)
R['s4.identity']=ident
def nos(t,n):
    f=fn(g1(t,r'equation (.*?) \+ c = 0'));a=(f(1.)+f(-1.))/2;b=(f(1.)-f(-1.))/2;c=0
    while b*b-4*a*c>=0: c+=1
    return c
R['s4.nosol']=nos
def consec(t,n):
    k,S=n[0],n[-1];st=3 if 'multiples' in t else 2 if ('even' in t or 'odd' in t) else 1
    for lo in range(-200,S+1):
        if lo*k+st*k*(k-1)//2==S:
            assert not('even' in t and lo%2) and not('odd' in t and lo%2==0) and not('multiples' in t and lo%3);return lo if 'smallest' in t else lo+st*(k-1)
R['a1.consec']=consec
def patt(t,n):
    a=n[1]-n[0];return n[0]+a*(n[3]-1) if 'How many does' in t else (n[3]-n[0])/a+1
R['a1.pattern']=patt
R['a1.scale']=lambda t,n:(n[3]-n[1])/(n[0]-n[2])
def stream(t,n): dn,up=n[0]/n[1],n[2]/n[3];return (dn-up)/2 if 'current' in t else (dn+up)/2
R['a2.stream']=stream
def comp(t,n):
    f=fn(g1(t,r'f\(x\) = (.*?) and'));h=fn(g1(t,r'g\(x\) = (.*?)\. '))
    if 'what is x' in t: v=f1(t,r'If f\(g\(x\)\) = (\S+),');z0,z1=f(h(0.)),f(h(1.));return (v-z0)/(z1-z0)
    return f(h(2.))-h(f(2.))
R['a3.compose']=comp
R['d1.avg']=lambda t,n:(lambda f,a,b:(f(b)-f(a))/(b-a))(fn(g1(t,r'f\(x\) = (.*?) from')),f1(t,r'from x = (\S+)'),f1(t,r'to x = (\S+)\.$'))
R['d1.sign']=lambda t,n:(lambda h,s:f"The graph is {'above' if h>0 else 'below'} the x-axis and {'rising' if s>0 else 'falling'}")(f1(t,r'^f\(\S+\) = (\S+)'),f1(t,r'f′\(\S+\) = (\S+)\. '))
def appr(t,n):
    P_=[(Z(a),Z(b)) for a,b in re.findall(r'f\((\d+)\) = (\S+)',t)];return (P_[2][1]-P_[0][1])/(P_[2][0]-P_[0][0])
R['d1.approx']=appr
def closed(t,n):
    f=fn(g1(t,r'f\(x\) = (.*?) for'));a,b=f1(t,r'for (\S+) ≤'),f1(t,r'x ≤ (\S+)\.$');v=[f(a+(b-a)*0+x/2) for x in range(0,int(2*(b-a))+1)];return max(v) if 'largest' in t else min(v)
R['d3.closed']=closed
def geom(t,n):
    if '√' in t: Rr=sqrt(f1(t,r'√\((\d+)'));lo=f1(t,r'from x = (\S+)');return quad(lambda u:(Rr*np.cos(u))**2,asin(lo/Rr),pi/2)/pi
    m=re.search(r'of (\d*)\|x − (\d+)\| from x = (\S+) to x = (\d+)',t);k,h,a,b=int(m[1] or 1),int(m[2]),Z(m[3]),int(m[4]);return quad(lambda x:k*np.abs(x-h),a,h)+quad(lambda x:k*np.abs(x-h),h,b)
R['i1.geom']=geom
def riem(t,n):
    f=fn(g1(t,r'f\(x\) = (.*?) from'));b=f1(t,r'to x = (\d+)');k=int(g1(t,r'with (\d) equal'));h=b/k;L='left' in t;s=sum(f(h*(i+(0 if L else 1)))*h for i in range(k));A=quad(f,0,b)
    return s if t.startswith('Estimate') else 'Too small' if s<A else 'Too big'
R['i1.riemann']=riem
R['i1.graph']=lambda t,n:abs(n[0]*n[1]-n[2]*n[3]) if 'where it started' in t else n[0]*n[1]+n[2]*n[3]
def trap(t,n):
    P_=[(int(a),int(b)) for a,b in re.findall(r'At (\d+): (\d+)',t)];return np.trapezoid([p[1] for p in P_],[p[0] for p in P_]) if hasattr(np,'trapezoid') else np.trapz([p[1] for p in P_],[p[0] for p in P_])
R['i2.trap']=trap
def wash(t,n):
    m=re.search(r'between y = (.*?) and y = (.*?) is spun around the line y = (\S+)\. ',t);f,h,c=fn(m[1]),fn(m[2]),Z(m[3]);X=bis(lambda x:f(x)-h(x),1e-3,50);return quad(lambda x:(f(x)-c)**2-(h(x)-c)**2,0,X)
R['i3.washer']=wash
def cross(t,n):
    f=fn(g1(t,r'under y = (.*?) from'));L=f1(t,r'to x = (\d+)');k=1 if 'are squares' in t else .5 if 'equal legs' in t else .25 if 'half their base' in t else 2;return quad(lambda x:k*f(x)**2,0,L)
R['i3.cross']=cross
def recip(t,n):
    m=re.search(r'If x ([+−]) (\d+)/x = (\d+)',t);s=1 if m[1]=='+' else -1;a,k=int(m[2]),int(m[3]);x=(k+sqrt(k*k-4*s*a))/2
    return x**4+a**4/x**4 if 'x⁴' in t else x*x+a*a/x/x if 'what is x²' in t else (x-s*a/x)**2
R['s4.recip']=recip
def av(t,n):
    if 'surface areas of' in t: return n[2]*sqrt(n[1]/n[0])**3
    return n[2]*((n[0]/n[1])**(1/3))**2
R['s4.areavol']=av
def rt(t,n):
    if 'must they' in t: return bis(lambda v:2/(1/n[0]+1/v)-n[1],.01,5000)
    return 2/(1/n[0]+1/n[1])
R['s4.roundtrip']=rt
def touch(t,n):
    f=fn(g1(t,r'parabola y = (.*?) at exactly'));L=g1(t,r'line y = (.*?) touches')
    if 'What is k' in t:
        h=fn(L.replace(' + k',''));x=np.linspace(-40,40,80001);return (f(x)-h(x)).min()
    h=fn(L);x=np.linspace(-40,40,80001);return x[np.abs(f(x)-h(x)).argmin()]
R['s4.touch']=touch
R['p2.circ']=lambda t,n:n[0]*n[2]**2/n[1]
# changed ones
R['p4.falloop']=lambda t,n:n[0]*10*n[2]/(n[3]*n[1])**2
R['p4.lc']=lambda t,n:n[1]*1e-6/sqrt(n[0]*1e-6*n[2]*1e-3)*1e3
def term(t,n):
    c=int(g1(t,r'F = (\d*)v²') or 1);return sqrt(n[0]*10/c) if 'settle' in t else 10-c*f1(t,r'falls at (\d+)')**2/n[0]
R['p4.terminal']=term
R['p4.spotE']=lambda t,n:'Line 1' if 'collision conserves energy' in t else 'No mistake' if '(1) Just after' in t else 'Line 2'
def limi(t,n):
    if 'hang over' in t: return f'(m₁ − m₂)g/(m₁ + m₂ + {n[0]//2})'
    k=n[0]; return f'{k}Mg/(M + {k})' if 'tension' in t else f'½·{k}Mv²/(M + {k})' if 'sticks' in t else f'{k}R/(R + {k})'
R['p4.limit']=limi
R['p2.power']=lambda t,n:n[0]*10*n[1]/n[2]
R['p2.impulse']=lambda t,n:(lambda M,v,u,T:M*(v+u)/T)(f1(t,r'^A (\S+) kg'),f1(t,r'wall at (\d+)'),f1(t,r'back at (\d+)'),f1(t,r'for (\S+) s'))
R['i3.spot']=lambda t,n:'The antiderivative should be a logarithm' if '/x dx' in t else 'The function blows up at x = 0, inside the interval' if 'from −' in t else 'Nothing. The answer is right'
def fen(t,n):
    p=2+(1 if 'split in two' in t else 2 if 'split in three' in t else 3 if 'split in four' in t else 0);x=np.linspace(0,n[0]/2,40001);return (x*(n[0]-2*x)/p).max()
R['d3.optbox']=fen
def lad2(t,n): L,r,x=n[:3];y=lambda s:np.sqrt(L*L-(x+r*s)**2);return -d(y,0,1e-5)
def sad2(t,n):
    f=fn(g1(t,r'f\(x, y\) = (.*?) has'),'x','y');m=re.search(r'point at \((\S+), (\S+)\)',t);a,b=Z(m[1]),Z(m[2]);h=1.
    gx=(f(a+h,b)-f(a-h,b))/2;gy=(f(a,b+h)-f(a,b-h))/2;assert abs(gx)<1e-9 and abs(gy)<1e-9
    th=np.linspace(0,2*pi,2001);v=f(a+np.cos(th),b+np.sin(th))-f(a,b);return 'Local minimum' if v.min()>0 else 'Local maximum' if v.max()<0 else 'Saddle point'
R['d4.saddle']=sad2

# ── added for the second 1.5 round; each by a different route than the template ──
def par2(t,n):
    f=P(t,r'to (.*?) = ','x','y');s=-f(1,0)/f(0,1)
    if 'Find q' not in t: return s
    m=re.search(r'through \((\S+), (\S+)\) and \((\S+), q\)',t);a,b,c=map(Z,m.groups());return bis(lambda q:f(c,q)-f(a,b) if f(0,1)>0 else f(a,b)-f(c,q),-500,500)
R['s2.par']=par2
def marg(t,n):
    p=f1(t,r'(\d+)% support');e=f1(t,r'error of (\d+) per');N=f1(t,r'town has (\d+)');c=[N*x/100 for x in np.linspace(p-e,p+e,201)];return max(c) if 'largest' in t else min(c)
R['s4.margin']=marg
def pw_(t,n):
    if 'lamp' in t: i,v,s=n[:3];return quad(lambda x:i*v,0,s)
    if 'charger' in t: return n[0]/n[1]
    return n[0]*n[1]**2
R['p1.power']=pw_
def coul(t,n):
    k=[int(x[1]) if x[1] else 1 for x in re.finditer(r"(?:charge|second's) (?:is multiplied by (\d+)|stays the same)",t)];assert len(k)==2,t
    d=re.search(r'is (multiplied|divided) by (\d+)\. What',t);r=float(d[2]) if d[1]=='multiplied' else 1/float(d[2]);return n[0]*(k[0]*k[1]/r**2)
R['p2.coulomb']=coul
def qe(t,n):
    M=f1(t,r'^An? (\S+) g')/1000;q=f1(t,r'charge of (\d+) μC')*1e-6;E=f1(t,r'field of (\d+) N/C');a=q*E/M
    return quad(lambda x:a,0,f1(t,r'after (\d+) s')) if 'after' in t else a
R['p2.qe']=qe
def qvb(t,n):
    if 'enters' in t:
        v=f1(t,r'at (\d+) m/s');y=rk(lambda x,y:np.array([y[1],-y[0]]),np.array([v,0.]),0,3,3000);return float(np.hypot(*y))
    r=n[0];a=f1(t,r'has (\d+) times the speed') if 'times the speed' in t else 1;b=f1(t,r'(\d+) times the charge') if 'times the charge' in t else 1;c=f1(t,r'(\d+) times as strong') if 'times as strong' in t else 1
    return bis(lambda x:x*b*c-r*a,0,1e4)
R['p2.qvb']=qvb
def mixr(t,n):
    V=f1(t,r'^An? (\d+) V');a=f1(t,r'with an? (\d+) Ω');b,c=map(float,re.search(r'by an? (\d+) Ω and an? (\d+) Ω',t).groups())
    x=np.linalg.solve(np.array([[1/a+1/b+1/c]]),np.array([V/a]))[0];return (V-x)/a if 'parallel pair' not in t.split('current through')[1] else x/b
R['p2.mixres']=mixr
def qc(t,n):
    a,b,v=n[:3]
    return bis(lambda q:q/a+q/b-v,0,1e5) if 'in series' in t else a*v+b*v
R['p2.qcap']=qc
def logi2(t,n):
    K=f1(t,r'P/(\d+)');a=f1(t,r'starts at (\d+)');b=f1(t,r'to reach (\d+)');return exp(simp(lambda u:1/(1-exp(u)/K),math.log(a),math.log(b)))
def simp(f,a,b,N=20000):
    h=(b-a)/N;return h/3*(f(a)+f(b)+4*sum(f(a+(2*i+1)*h) for i in range(N//2))+2*sum(f(a+2*i*h) for i in range(1,N//2)))
R['i4.logistic']=logi2
def res2(t,n):
    e=g1(t,r'follows (.*?) = ');q=lambda s:(lambda m:float(m[1] or 1) if m else None)(re.search(r'(\d*)'+s,e));M,b=q('y″'),q('y′');k=float(re.search(r'(\d*)y$',e)[1] or 1)
    A=lambda u:(k-M*u)**2+b*b*u
    lo,hi=0.,k/M+1
    for _ in range(200):
        x,y=lo+(hi-lo)*.381966,lo+(hi-lo)*.618034
        if A(x)<A(y): hi=y
        else: lo=x
    return round((lo+hi)/2,5)
R['i4.reson']=res2
def mix2(t,n):
    c,V,r,s=n[:4]
    if 'ln(' in t:
        T=re.search(r'after (\d+)·ln\((\d+)\)',t);T=float(T[1])*math.log(float(T[2]));return float(np.ravel(rk(lambda x,y:c*r-r*y/V,np.array([s]),0,T,800))[0])
    return c*r-r*s/V
R['i4.mixing']=mix2
def lt2(t,n):
    N=n[0];s=f1(t,r'sides of (\d+) cm')/100;I=f1(t,r'carries (\d+) A');B=f1(t,r'uniform (0\.\d) T')
    th=90-f1(t,r'at an? (\d+)° angle') if 'flat face' in t else f1(t,r'makes a (\d+)°')
    nn=np.array([math.cos(math.radians(th)),math.sin(math.radians(th)),0]);return float(np.linalg.norm(np.cross(N*I*s*s*nn,[B,0,0])))
R['p4.looptorque']=lt2
if __name__=='__main__':
    from collections import Counter,defaultdict
    ok=Counter();bad=defaultdict(list);miss=Counter();par_,mod=int(sys.argv[1]),int(sys.argv[2]);np.seterr(all='ignore')
    for i,l in enumerate(open('../out/bank.jsonl')):
        if i%mod!=par_: continue
        o=json.loads(l);k=o['id'];n=[int(x) for x in re.findall(r'[0-9]+',o['t'])]
        try:
            if o['c'] in('Integral','Derivative'): v=generic(o)
            elif k in R: v=R[k](o['t'],n)
            else: miss[k]+=1;continue
            good=(v==o['a']) if 'o' in o else abs(float(v)-val(o['a']))<=1e-5*max(1,abs(val(o['a'])))
        except Exception as ex: good=False;v=repr(ex)[:120]
        if good: ok[k]+=1
        else: bad[k].append((o['t'],o['a'],str(v)))
    print('OK',sum(ok.values()),'types',len(ok),'BAD',sum(map(len,bad.values())),'MISSING',dict(miss))
    for k,v in bad.items(): print('✗',k,len(v),'of',len(v)+ok[k],v[0])
