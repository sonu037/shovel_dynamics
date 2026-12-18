import sys; sys.path.insert(0,'M2/experiments/07_model_perturbation/rev2'); from prototype_p07lib import *
import glob
D='M2/experiments/04_frequency_sweep/rev2/'
def win(S):
    i=(S['t']>=S['trim']-1e-9) if 'cal' not in S else ((S['t']>=10-1e-9)&(S['t']<=30+1e-9)); return {k:(v[i] if isinstance(v,np.ndarray) and v.size==S['t'].size else v) for k,v in S.items()}
def ident(Ss,c,chan):
    A=[];y=[]
    for S in Ss:
        q3,q3d,q3dd,d4,d4d,d4dd=[S[k] for k in('q3','q3d','q3dd','d4','d4d','d4dd')]; r=d4+c; z=0*q3
        y3=S['tau3_meas']+S['Qq3_pred']; y4=S['f4_meas']+S['Qd4_pred']
        # cols: Md, Izz, fv3, fv4
        A3=np.c_[r**2*q3dd+2*r*d4d*q3d+P['g']*r*np.cos(q3), q3dd, q3d, z]
        A4=np.c_[d4dd-r*q3d**2+P['g']*np.sin(q3), z, z, d4d]
        if chan in('saddle','joint'): A.append(A3); y.append(y3)
        if chan in('crowd','joint'): A.append(A4*10.0); y.append(y4*10.0)  # fixed 10 m row weight for prototype only
    A=np.vstack(A); y=np.concatenate(y)
    if chan=='saddle': A=A[:,:3]
    if chan=='crowd': A=A[:,[0,3]]
    th=np.linalg.lstsq(A,y,rcond=None)[0]
    full=dict(Md=th[0]); 
    if chan=='saddle': full.update(Izz=th[1],fv3=th[2],fv4=P['fv4'])
    elif chan=='crowd': full.update(Izz=P['Izz'],fv3=P['fv3'],fv4=th[1])
    else: full.update(Izz=th[1],fv3=th[2],fv4=th[3])
    return full
def recover(S,par,c):
    t3,f4=model(S,par['Md'],par['Izz'],c,par['fv3'],par['fv4'])
    Q3=t3-S['tau3_meas']; Q4=f4-S['f4_meas']
    s=S['d4']+P['xref']; q=S['q3']
    Fy=(Q3/s)*np.cos(q)+Q4*np.sin(q); Fx=-(Q3/s)*np.sin(q)+Q4*np.cos(q)
    return Fy-S['Fy'], Fx-S['Fx']
def lc(k):
    S=load(D+f'MS02P04_rev2_ED_{k}_w0p314.mat'); S['cal']=1; return S
cal={k:win(lc(k)) for k in 'WN'}
val=[win(load(f)) for f in sorted(glob.glob(D+'MS02P04_rev2_FXY_XY_*.mat'))]
for chan in ['saddle','joint']:
  for calk in ['W','N','WN']:
    Ss=[cal[k] for k in calk]
    for dc in [0,-0.10,-0.05,0.05,0.10]:
        c=P['c']+dc; p=ident(Ss,c,chan)
        e=[recover(S,p,c) for S in val]
        ey=np.concatenate([a for a,b in e]); ex=np.concatenate([b for a,b in e])
        print(f"{chan:6s} cal={calk:2s} dc={dc:+.2f} Md={100*(p['Md']/P['Md']-1):+8.3f}% Izz={p['Izz']:12.0f} fv3={p['fv3']:9.1f} fv4={p['fv4']:8.1f} | val Fy bias {ey.mean()/1e3:+7.3f} rms {np.sqrt((ey**2).mean())/1e3:6.3f} kN, Fx bias {ex.mean()/1e3:+7.3f} rms {np.sqrt((ex**2).mean())/1e3:6.3f} kN")

print('--- joint L_n sweep, cal=WN, dc=+0.10 / -0.10')

def identL(Ss,c,L):
    A=[];y=[]
    for S in Ss:
        q3,q3d,q3dd,d4,d4d,d4dd=[S[k] for k in('q3','q3d','q3dd','d4','d4d','d4dd')]; r=d4+c; z=0*q3
        A.append(np.c_[r**2*q3dd+2*r*d4d*q3d+P['g']*r*np.cos(q3), q3dd, q3d, z]); y.append(S['tau3_meas']+S['Qq3_pred'])
        A.append(L*np.c_[d4dd-r*q3d**2+P['g']*np.sin(q3), z, z, d4d]); y.append(L*(S['f4_meas']+S['Qd4_pred']))
    th=np.linalg.lstsq(np.vstack(A),np.concatenate(y),rcond=None)[0]; return dict(Md=th[0],Izz=th[1],fv3=th[2],fv4=th[3])
for L in [1,3,10]:
  for dc in [-0.10,0.10]:
    c=P['c']+dc; p=identL([cal['W'],cal['N']],c,L); e=[recover(S,p,c) for S in val]
    ey=np.concatenate([a for a,b in e]); ex=np.concatenate([b for a,b in e])
    print(f"L={L:3d} dc={dc:+.2f} Md={100*(p['Md']/P['Md']-1):+7.3f}% Izz={p['Izz']:9.0f} fv3={p['fv3']:9.1f} fv4={p['fv4']:8.1f} | Fy {ey.mean()/1e3:+.3f}/{np.sqrt((ey**2).mean())/1e3:.3f} Fx {ex.mean()/1e3:+.3f}/{np.sqrt((ex**2).mean())/1e3:.3f} kN")
print('--- crowd only, cal=WN')
for dc in [-0.10,0.10]:
    c=P['c']+dc; p=ident([cal['W'],cal['N']],c,'crowd'); e=[recover(S,p,c) for S in val]
    ey=np.concatenate([a for a,b in e]); ex=np.concatenate([b for a,b in e])
    print(f"dc={dc:+.2f} Md={100*(p['Md']/P['Md']-1):+7.3f}% fv4={p['fv4']:8.1f} | Fy {ey.mean()/1e3:+.3f}/{np.sqrt((ey**2).mean())/1e3:.3f} Fx {ex.mean()/1e3:+.3f}/{np.sqrt((ex**2).mean())/1e3:.3f} kN")
print('--- control: base-parameter identifier (c free), saddle+crowd L=1')
A=[];y=[]
for S in [cal['W'],cal['N']]:
    q3,q3d,q3dd,d4,d4d,d4dd=[S[k] for k in('q3','q3d','q3dd','d4','d4d','d4dd')]; z=0*q3
    # tau3 = Izz' q3dd + Md(d4^2 q3dd+2 d4 d4d q3d + g d4 cos) + Mdc(2 d4 q3dd + 2 d4d q3d + g cos) + fv3 q3d ; Izz'=Izz+Md c^2
    A.append(np.c_[d4**2*q3dd+2*d4*d4d*q3d+P['g']*d4*np.cos(q3), 2*d4*q3dd+2*d4d*q3d+P['g']*np.cos(q3), q3dd, q3d, z]); y.append(S['tau3_meas']+S['Qq3_pred'])
    A.append(np.c_[d4dd-d4*q3d**2+P['g']*np.sin(q3), -q3d**2, z, z, d4d]); y.append(S['f4_meas']+S['Qd4_pred'])
th=np.linalg.lstsq(np.vstack(A),np.concatenate(y),rcond=None)[0]
Md,Mdc,Ip,fv3,fv4=th; c=Mdc/Md
print(f"Md {Md:.6f} c {c:.9f} Izz {Ip-Md*c**2:.4f} fv3 {fv3:.6f} fv4 {fv4:.6f}")
print('val files:',[f.split('/')[-1] for f in sorted(glob.glob(D+'MS02P04_rev2_FXY_XY_*.mat'))])
