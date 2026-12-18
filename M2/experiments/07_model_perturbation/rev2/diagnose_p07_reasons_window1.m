function diagnose_p07_reasons_window1
% Diagnostic for SPEC.md, 'Physical reason for each prediction' (MS02P07 rev2).
% Calibration window [10, 30] s (one period); the 25 s version is diagnose_p07_reasons.m.
% Not part of the frozen run; reads the MS02P04 rev2 files and prints only.
% Exact identity: y = A(c)*th, so th_w = th - A(cw)\((A(cw)-A(c))*th); the misfit splits into
% gravity, r^2*qdd (inertia) and 2*r*dd*qd (Coriolis) parts, which add up.
repo=fileparts(fileparts(fileparts(fileparts(fileparts(mfilename('fullpath')))))); addpath(fullfile(repo,'M1','scripts')); P=shovel_params();
src=fullfile(repo,'M2','experiments','04_frequency_sweep','rev2'); th=[P.m;P.Izz;P.fv3;P.fv4]; g=P.g;
f=dir(fullfile(src,'MS02P04_rev2_FXY_XY_*.mat')); nm=[{'MS02P04_rev2_ED_W_w0p314.mat','MS02P04_rev2_ED_N_w0p314.mat'},{f.name}];
X=cell(1,numel(nm));
for k=1:numel(nm)
  A=load(fullfile(src,nm{k})); R=A.R; i=R.t(:)>=5; s=struct('t',R.t(i));
  for q={'q3','q3d','q3dd','d4','d4d','d4dd','Fx','Fy'}, v=R.sig.(q{1})(:); s.(q{1})=v(i); end
  X{k}=s; r=s.d4+P.c;
  fprintf('%-34s q3 %.2f..%.2f deg |q3d|max %.4f | r %.3f..%.3f mean %.3f | s %.3f..%.3f | corr(r,q3dd) %.3f corr(r,q3d) %.3f | mean q3d %.5f\n',nm{k},rad2deg(min(s.q3)),rad2deg(max(s.q3)),max(abs(s.q3d)),min(r),max(r),mean(r),min(s.d4)+1.5,max(s.d4)+1.5,cc(r,s.q3dd),cc(r,s.q3d),mean(s.q3d));
end
cut=@(D,e) cellfun(@(s) structfun(@(v) v(s.t>=10-1e-9 & s.t<=e),s,'uni',0),D,'uni',0);
X(1:2)=cut(X(1:2),30+1e-9); W=X(1);N=X(2);B=X(1:2);
for k=1:2, s=X{k}; fprintf('cal %d: %d samples, t %.2f..%.2f\n',k,numel(s.t),s.t(1),s.t(end)); end
fprintf('\nShift of each parameter by misfit part (Md %%, Izz, fv3, fv4); dc=+0.10\n');
part('S  CAL_W ',W,.1,'S',1); part('S  CAL_N ',N,.1,'S',1); part('S  W+N   ',B,.1,'S',1); part('S W+N -.1',B,-.1,'S',1); part('C  W+N   ',B,.1,'C',1);
for L=[1 3 10 100 1000], part(sprintf('J%-4g W+N ',L),B,.1,'J',L); end
fprintf('\nSame, without the repeated end sample: 10 <= t < 30 s\n');
Bc=cut(B,30-1e-9);
part('S  W     ',cut(W,30-1e-9),.1,'S',1); part('S  W+N   ',Bc,.1,'S',1); part('J10  W+N ',Bc,.1,'J',10);
fprintf('\nForce bias split [kN], W+N, dc=+0.10, pooled validation: from saddle torque error Q3 and crowd force error Q4\n');
for c={'S','C','J','J','J','J','J';1,1,1,3,10,100,1000}
  [~,T]=shift(B,.1,c{1},c{2}); o=zeros(1,4); n=0;
  for k=3:numel(X), x=X{k}; [S0,W0]=cols(x,P.c); [S1,W1]=cols(x,P.c+.1); e3=S1*T-S0*th; e4=W1*T-W0*th; s=x.d4+1.5;
    o=o+sum([e3./s.*cos(x.q3), e4.*sin(x.q3), -e3./s.*sin(x.q3), e4.*cos(x.q3)]); n=n+numel(s); end
  fprintf('%s Ln %4g | Fy: Q3 %+.3f Q4 %+.3f total %+.3f | Fx: Q3 %+.3f Q4 %+.3f total %+.3f\n',c{1},c{2},o(1)/n/1e3,o(2)/n/1e3,(o(1)+o(2))/n/1e3,o(3)/n/1e3,o(4)/n/1e3,(o(3)+o(4))/n/1e3);
end
A=[];for k=1:2, x=X{k};d=x.d4;z=0*d; A=[A; d.^2.*x.q3dd+2*d.*x.d4d.*x.q3d+g*d.*cos(x.q3), 2*d.*x.q3dd+2*x.d4d.*x.q3d+g*cos(x.q3), x.q3dd, x.q3d, z; x.d4dd-d.*x.q3d.^2+g*sin(x.q3), -x.q3d.^2, z, z, x.d4d]; end %#ok<AGROW>
fprintf('\nControl regressor: rank %d of 5, cond (unit columns) %.2f\n',rank(A./vecnorm(A)),cond(A./vecnorm(A)));
  function [S,W2,G]=cols(x,c)
    r=x.d4+c;z=0*r; G={g*r.*cos(x.q3), r.^2.*x.q3dd, 2*r.*x.d4d.*x.q3d, -r.*x.q3d.^2};
    S=[G{1}+G{2}+G{3},x.q3dd,x.q3d,z]; W2=[x.d4dd+G{4}+g*sin(x.q3),z,z,x.d4d];
  end
  function [D,T]=shift(Ds,dc,ch,L)
    A1=[];M=[];
    for j=1:numel(Ds), [~,~,G0]=cols(Ds{j},P.c); [S1,W1,G1]=cols(Ds{j},P.c+dc); z=zeros(size(S1,1),1);
      m3=th(1)*[G1{1}-G0{1},G1{2}-G0{2},G1{3}-G0{3},z]; m4=th(1)*[z,z,z,G1{4}-G0{4}];
      if ch~='C', A1=[A1;S1];M=[M;m3]; end
      if ch~='S', l=1; if ch=='J', l=L; end, A1=[A1;l*W1];M=[M;l*m4]; end, end
    id=struct('S',1:3,'C',[1 4],'J',1:4); id=id.(ch); nn=vecnorm(A1(:,id)); D=zeros(4,4); D(id,:)=-((A1(:,id)./nn)\M)./nn.'; T=th+sum(D,2);
  end
  function part(lbl,Ds,dc,ch,L)
    D=shift(Ds,dc,ch,L); D(1,:)=100*D(1,:)/th(1); lab={'gravity','r^2 qdd','Coriolis','crowd centripetal'};
    fprintf('%s total: Md %+.4f%% Izz %+.0f fv3 %+.1f fv4 %+.1f\n',lbl,sum(D,2));
    for j=1:4, if any(D(:,j)), fprintf('      %-18s %+.4f%% %+.0f %+.1f %+.1f\n',lab{j},D(:,j)); end, end
  end
end
function r=cc(a,b), q=corrcoef(a,b); r=q(1,2); end
