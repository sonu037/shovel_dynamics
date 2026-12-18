import h5py, numpy as np
P=dict(Md=54300., Izz=287900., c=-1.32, fv3=3800., fv4=1473., g=9.80665, xref=1.50)
def load(f):
    h=h5py.File(f,'r'); R=h['R']; S={k:np.array(R['sig'][k]).ravel() for k in R['sig'].keys()}
    S['t']=np.array(R['t']).ravel(); S['trim']=float(np.array(R['opt']['TrimStart']).ravel()[0]); return S
def model(S,Md,Izz,c,fv3,fv4,g=P['g']):
    q3,q3d,q3dd,d4,d4d,d4dd=[S[k] for k in('q3','q3d','q3dd','d4','d4d','d4dd')]
    r=d4+c
    t3=(Izz+Md*r**2)*q3dd+2*Md*r*d4d*q3d+Md*g*r*np.cos(q3)+fv3*q3d
    f4=Md*d4dd-Md*r*q3d**2+Md*g*np.sin(q3)+fv4*d4d
    return t3,f4
