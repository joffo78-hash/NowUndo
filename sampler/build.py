import os,shutil,soundfile as sf,xml.etree.ElementTree as ET
SRC='/tmp/claude-0/s/971700773341/scratchpad/zip/enregistr#U00e9s/'
OUT='/home/user/NowUndo/sampler/GlassPercSampler'
groups=[
 ('LA 440',  'FF3B82C4',['A440','A 440 2eme','A 440 3 eme','A 440 4eme','A 440 4 eme']),
 ('SI b',    'FF2E9E6B',['sib','sib plus cour','sib plus tendu','sib liong one shot','04','encore sib','2 verres La SI B','double notes']),
 ('Percu fa/fa#','FFC4573B',['percu 1 entre fa et fa diese','percu 2 entre fa et fa diese','percu 3 entre fa et fa diese','percu 4 instable','percu 5 instable']),
 ('Percu B (La)','FFC49A3B',['percu B1','percu B2','percu b3']),
 ('Divers',  'FF8E5BB5',['plusieurs percus','rythmique ','verse eau ']),
]
pitch={'A440':'A5+24c','A 440 2eme':'A5+19c','A 440 3 eme':'A5+19c','A 440 4eme':'A5+11c','A 440 4 eme':'A5+14c',
'sib':'A#5+28c','sib plus cour':'A#5+25c','sib plus tendu':'A#5+35c','sib liong one shot':'A#5+25c','04':'A#5+25c','encore sib':'A#5-4c','2 verres La SI B':'A5/A#5','double notes':'A#5-22c',
'percu 1 entre fa et fa diese':'~F#5-40c','percu 2 entre fa et fa diese':'F#5-22c','percu 3 entre fa et fa diese':'F5+46c','percu 4 instable':'instable','percu 5 instable':'F#5-38c',
'percu B1':'A5+40c','percu B2':'A5+21c','percu b3':'A5+21c','plusieurs percus':'E5-35c','rythmique ':'rythme','verse eau ':'D#5'}
names=['C','C#','D','D#','E','F','F#','G','G#','A','A#','B']
def nn(m): return names[m%12]+str(m//12-2)       # convention DecentSampler : 60 = C3
shutil.rmtree(OUT,ignore_errors=True); os.makedirs(OUT+'/Samples')
root=ET.Element('DecentSampler',minVersion='1.0.0')
ui=ET.SubElement(root,'ui',width='900',height='560',bgColor='FF1E1E24')
tab=ET.SubElement(ui,'tab',name='main')
ET.SubElement(tab,'label',x='20',y='10',width='860',height='40',text='Glass & Perc Sampler',textColor='FFFFFFFF',textSize='28')
defs=[('Attack','ENV_ATTACK',0.0,0.001,10,'0.001'),('Decay','ENV_DECAY',0.0,1.0,10,'1.0'),('Sustain','ENV_SUSTAIN',0,1.0,1,'1.0'),('Release','ENV_RELEASE',0,0.5,10,'0.5')]
for i,(lab,par,mn,val,mx,_) in enumerate(defs):
    k=ET.SubElement(tab,'labeled-knob',x=str(40+i*110),y='60',width='100',height='110',label=lab,type='float',
        minValue=str(mn),maxValue=str(mx),value=str(val),textColor='FFFFFFFF',textSize='13',
        trackForegroundColor='FFFFB347',trackBackgroundColor='FF555560',tooltip=lab+' (s)' if par!='ENV_SUSTAIN' else 'Sustain (0-1)',
        skew='3' if par!='ENV_SUSTAIN' else '1')
    ET.SubElement(k,'binding',type='amp',level='instrument',position='0',parameter=par)
k=ET.SubElement(tab,'labeled-knob',x='520',y='60',width='100',height='110',label='Volume',type='float',minValue='0',maxValue='1',value='0.8',
    textColor='FFFFFFFF',textSize='13',trackForegroundColor='FF7FD1AE',trackBackgroundColor='FF555560')
ET.SubElement(k,'binding',type='amp',level='instrument',position='0',parameter='AMP_VOLUME')
ET.SubElement(tab,'label',x='640',y='80',width='240',height='80',text='Chaque touche joue son echantillon a sa hauteur d\'origine (pas de transposition).',textColor='FFBBBBBB',textSize='13')
kb=ET.SubElement(ui,'keyboard')
grp=ET.Element('groups',attack='0.001',decay='1.0',sustain='1.0',release='0.5')
g=ET.SubElement(grp,'group',name='All',ampVelTrack='0.5')
key=60; col_x=[20,300,590]; 
rows=[]
for gname,color,items in groups:
    for it in items:
        src=it+'.wav'; assert os.path.exists(SRC+src),src
        slug=it.strip().replace(' ','_')
        dst=f'{key:03d}_{nn(key).replace("#","s")}_{slug}.wav'
        shutil.copy(SRC+src,OUT+'/Samples/'+dst)
        ET.SubElement(g,'sample',path='Samples/'+dst,rootNote=str(key),loNote=str(key),hiNote=str(key),pitchKeyTrack='0')
        rows.append((key,gname,it.strip()))
        key+=1
    ET.SubElement(kb,'color',loNote=str(key-len(items)),hiNote=str(key-1),color=color)
# liste affectations : 3 colonnes de 8
for i,(k,gname,it) in enumerate(rows):
    c,r=divmod(i,8)
    ET.SubElement(tab,'label',x=str(20+c*290),y=str(200+r*28),width='280',height='26',
        text=f'{nn(k)}  ({k})  {it}  [{pitch.get(it if it in pitch else it+" ", "")}]'.replace('[]',''),textColor='FFE8E8E8',textSize='13')
root.append(grp)
ET.indent(root)
ET.ElementTree(root).write(OUT+'/GlassPercSampler.dspreset',encoding='UTF-8',xml_declaration=True)
for r in rows: print(r)
