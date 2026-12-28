from eng import *
cfg={'harp':(-2,.35,[HighpassFilter(90)]),'low':(-3,.12,[]),'pad':(-6,.55,[HighpassFilter(110),HighShelfFilter(5000,-3)]),
'lute':(2.5,.32,[HighpassFilter(110),PeakFilter(2600,-3,1),HighShelfFilter(6000,-4),LowShelfFilter(260,2.5)]),
'nay':(-1,.6,[HighShelfFilter(6500,-3)]),'psal':(-7,.8,[HighShelfFilter(4000,-4)]),'bell':(-2,1.2,[HighShelfFilter(2500,-6)]),'drum':(1,.35,[HighShelfFilter(5000,-3)])}

for b,d in(('low',6),('drum',7),('harp',1),('pad',-1)):cfg[b]=(cfg[b][0]+d,)+cfg[b][1:]
B=bake('porto',cfg);print({b:round(float(lufs(y)),1) for b,y in B.items()})
y=master(sum(B.values()),-19,ratio=1.5);sf.write('porto.wav',y,SR,subtype='PCM_16');print('porto',len(y)/SR,round(float(lufs(y)),1),np.abs(y).max())
