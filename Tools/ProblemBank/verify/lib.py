import re,math,json,sys
from fractions import Fraction as F
from math import pi,sqrt,sin,cos,tan,log,exp,asin,acos,atan,floor,comb,factorial,gcd,isclose,inf
import numpy as np
SUP=dict(zip("⁰¹²³⁴⁵⁶⁷⁸⁹⁻","0123456789-"))
_c={}
def cv(e):
    "math text -> python expression"
    s=e.replace('−','-').replace('·','*').replace('×','*').strip()
    s=re.sub(r'([⁰¹²³⁴⁵⁶⁷⁸⁹⁻]+)',lambda m:'**('+''.join(SUP[c] for c in m[1])+')',s)
    s=s.replace('^','**').replace('⅔','(2/3)')
    s=s.replace('eˣ','exp(x)').replace('eʸ','exp(y)')
    s=re.sub(r'(?<![a-wyz])e\*\*\(',' exp(',s)
    s=re.sub(r'⌊([^⌋]*)⌋',r' floor(\1)',s)
    s=re.sub(r'\|([^|]*)\|',r' abs(\1)',s)
    s=re.sub(r'√\(',' sqrt(',s); s=re.sub(r'√(\d+|[a-z])',r' sqrt(\1)',s)
    s=re.sub(r'(?<![a-z])(sin|cos|tan|sec|ln)\s*\*\*\((\-?\d+)\)\s*\(',r' \1P\2(',s)
    for p in re.findall(r'(sin|cos|tan|sec)P(\d+)\(',s): pass
    s=re.sub(r'(?<![a-z])ln(P?\d*)\(',r' log\1(',s); s=re.sub(r'(?<![a-z])ln (x|\d+)',r' log(\1)',s)
    s=s.replace('arctan',' atan').replace('arcsin',' asin').replace('arccos',' acos').replace('π',' pi ')
    # implicit multiplication via tokens
    tk=re.findall(r'\d+\.?\d*|(?:sin|cos|tan|sec|log)P\d+|sin|cos|tan|sec|log|exp|sqrt|abs|floor|atan|asin|acos|pi|\*\*|[a-zA-Z]|[-+*/()]',s)
    out=[];fn=('sin','cos','tan','sec','log','exp','sqrt','abs','floor','atan','asin','acos')
    isf=lambda a:a in fn or re.match(r'(sin|cos|tan|sec|log)P\d+$',a)
    for a in tk:
        if out:
            p=out[-1]
            L=(p==')' or re.match(r'\d',p) or (re.match(r'[a-zA-Z]',p) and not isf(p)))
            R=(a=='(' or re.match(r'\d',a) or re.match(r'[a-zA-Z]',a))
            if L and R: out.append('*')
        out.append(a)
    return ''.join(out)
def sec(x): return 1/np.cos(x)
NS=dict(sin=np.sin,cos=np.cos,tan=np.tan,sec=sec,log=np.log,exp=np.exp,sqrt=np.sqrt,floor=np.floor,atan=np.arctan,asin=np.arcsin,acos=np.arccos,pi=pi,abs=np.abs)
for nm in('sin','cos','tan','sec','log'):
    for k in range(2,10): NS[f'{nm}P{k}']=(lambda f,k:lambda x:f(x)**k)(NS[nm],k)
def fn(e,*v):
    v=v or('x',)
    c=cv(e)
    # fold a*b/c*x ok left-assoc
    f=eval('lambda '+','.join(v)+':'+c,dict(NS)); return f
GX,GW=np.polynomial.legendre.leggauss(60)
def quad(f,a,b,pieces=1):
    tot=0;h=(b-a)/pieces
    for k in range(pieces):
        lo=a+k*h; x=lo+(GX+1)*h/2; y=f(x); y=np.broadcast_to(y,x.shape); tot+=float((y*GW).sum()*h/2)
    return tot
def num(s):
    s=s.strip()
    if s=='∞': return inf
    return float(eval(cv(s),dict(NS)))
def d(f,x,h=1e-3):  # 8th-order central
    c=[4/5,-1/5,4/105,-1/280]
    return sum(k*(f(x+(i+1)*h)-f(x-(i+1)*h)) for i,k in enumerate(c))/h
def d2(f,x,h=5e-3): return d(lambda z:d(f,z,h),x,h)
def rk(f,y,a,b,n=400):
    h=(b-a)/n;t=a;y=np.array(y,float)
    for _ in range(n):
        k1=f(t,y);k2=f(t+h/2,y+h/2*k1);k3=f(t+h/2,y+h/2*k2);k4=f(t+h,y+h*k3)
        y=y+h/6*(k1+2*k2+2*k3+k4);t+=h
    return y
def bis(f,a,b):
    fa=f(a)
    for _ in range(200):
        m=(a+b)/2
        if (f(m)>0)==(fa>0): a=m
        else: b=m
    return (a+b)/2
def g1(t,p): 
    m=re.search(p,t); return m[1]
