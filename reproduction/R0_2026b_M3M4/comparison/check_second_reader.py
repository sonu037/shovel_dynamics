# Second reader of the R0-M3M4-26b comparison: plain h5py and scipy.io, without matflat.py or compare_R0_M3M4.py.
# Written after the comparison (22 Dec 2026), not part of the locked files. Run: python -I check_second_reader.py
import h5py, subprocess, io, json, numpy as np, os, glob, hashlib
import scipy.io as sio
from pathlib import Path
ROOT=str(Path(__file__).resolve().parents[3]); R=ROOT+"/reproduction/R0_2026b_M3M4/"
ex=json.load(open(R+'experiments.json'))['experiments']
def walk5(v,p,o):
    if hasattr(v,'_fieldnames'):
        for f in v._fieldnames: walk5(getattr(v,f),p+'.'+f,o)
    elif isinstance(v,np.ndarray) and v.dtype==object:
        for i,x in enumerate(v.ravel()): walk5(x,p+f'({i})',o)
    else: o[p]=v
def walk7(g,p,o):
    for k in g:
        if k=='#refs#': continue
        v=g[k]
        if isinstance(v,h5py.Group): walk7(v,p+'.'+k,o)
        else: o[p+'.'+k]=(v[()], v.attrs.get('MATLAB_class'))
def load(b):
    o={}
    try:
        with h5py.File(io.BytesIO(b),'r') as f: walk7(f,'',o)
        return 'v7.3',o
    except OSError:
        m=sio.loadmat(io.BytesIO(b),struct_as_record=False,squeeze_me=True)
        for k,v in m.items():
            if not k.startswith('__'): walk5(v,'.'+k,o)
        return 'v5/7',o
for e in ex:
    for out in e['outputs']:
        if out['kind']!='mat': continue
        new=[p for p in glob.glob(f"{R}out/{e['id']}/{out['dir']}/*.mat")]
        assert len(new)==1
        a=subprocess.run(['git','-C',ROOT,'show',f"{e['results_commit']}:{out['archive']}"],check=True,capture_output=True).stdout
        n=open(new[0],'rb').read()
        fa,A=load(a); fn,N=load(n)
        print(e['id'],fa,fn,len(A),len(N),'same keys',A.keys()==N.keys(),'md5 differ',hashlib.md5(a).hexdigest()!=hashlib.md5(n).hexdigest())
        same=0;num=0
        for k in A:
            x=A[k][0] if isinstance(A[k],tuple) else A[k]; y=N[k][0] if isinstance(N[k],tuple) else N[k]
            x=np.asarray(x);y=np.asarray(y)
            c=A[k][1] if isinstance(A[k],tuple) else None
            if x.dtype.kind in 'fiub' and c!=b'char' and c not in(b'cell',b'string'):
                num+=1; eq=np.array_equal(x,y,equal_nan=x.dtype.kind=='f'); same+=eq
                if not eq: print('   ',k,np.nanmax(abs(x.astype(float)-y.astype(float))), np.nanmax(abs(x)))
            elif not np.array_equal(x,y):
                f=lambda z: ''.join(map(chr,z.ravel())) if z.dtype.kind=='u' else str(z)
                print('   text',k,'|',f(x)[:110],'|',f(y)[:110])
        print('   numeric',num,'identical',same)
