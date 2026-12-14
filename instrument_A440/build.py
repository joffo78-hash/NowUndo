import os,shutil,xml.etree.ElementTree as ET
SRC='/root/.claude/uploads/e822dac1-4834-5aae-837c-64152672626d/'
OUT='/home/user/NowUndo/instrument_A440/A440_Velocity'
ROOT=81                      # 890 Hz ~ La5 : joué tel quel sur la touche La (MIDI 81)
# (fichier, nom, désaccord mesuré en cents par rapport à 880 Hz, plage de vélocité) - du plus doux au plus fort
layers=[('6d9e20ea-A_440_4eme.wav','A440_4eme_doux',12.4,1,32),
        ('3b98d705-A_440_4_eme.wav','A440_4_eme_moyen',16.2,33,64),
        ('d8fc8b97-A_440_2eme.wav','A440_2eme_fort',19.7,65,96),
        ('f4c1ba50-A_440_3_eme.wav','A440_3_eme_tres_fort',21.4,97,127)]
shutil.rmtree(OUT,ignore_errors=True); os.makedirs(OUT+'/Samples')
root=ET.Element('DecentSampler',minVersion='1.0.0')
ui=ET.SubElement(root,'ui',width='640',height='300',bgColor='FF1E1E24')
tab=ET.SubElement(ui,'tab',name='main')
ET.SubElement(tab,'label',x='20',y='10',width='600',height='40',text='A440 Velocity Instrument',textColor='FFFFFFFF',textSize='26')
for i,(lab,par,val) in enumerate([('Attack','ENV_ATTACK',0.001),('Decay','ENV_DECAY',1.0),('Sustain','ENV_SUSTAIN',1.0),('Release','ENV_RELEASE',0.6)]):
    k=ET.SubElement(tab,'labeled-knob',x=str(30+i*110),y='70',width='100',height='110',label=lab,type='float',
        minValue='0',maxValue='1' if par=='ENV_SUSTAIN' else '10',value=str(val),textColor='FFFFFFFF',textSize='13',
        trackForegroundColor='FFFFB347',trackBackgroundColor='FF555560',skew='1' if par=='ENV_SUSTAIN' else '3',
        tooltip='Sustain (0-1)' if par=='ENV_SUSTAIN' else lab+' (s)')
    ET.SubElement(k,'binding',type='amp',level='instrument',position='0',parameter=par)
k=ET.SubElement(tab,'labeled-knob',x='490',y='70',width='100',height='110',label='Volume',type='float',minValue='0',maxValue='1',value='0.8',
    textColor='FFFFFFFF',textSize='13',trackForegroundColor='FF7FD1AE',trackBackgroundColor='FF555560')
ET.SubElement(k,'binding',type='amp',level='instrument',position='0',parameter='AMP_VOLUME')
ET.SubElement(tab,'label',x='30',y='200',width='590',height='80',textColor='FFBBBBBB',textSize='13',
  text='Racine : La (MIDI 81, 890 Hz). 4 couches de velocite : doux 1-32 | moyen 33-64 | fort 65-96 | tres fort 97-127. Clavier etendu sur toute la tessiture.')
ET.SubElement(ui,'keyboard')
grp=ET.SubElement(root,'groups',attack='0.001',decay='1.0',sustain='1.0',release='0.6')
g=ET.SubElement(grp,'group',name='A440',ampVelTrack='0.3')
for f,name,cents,lo,hi in layers:
    shutil.copy(SRC+f,OUT+f'/Samples/{name}.wav')
    ET.SubElement(g,'sample',path=f'Samples/{name}.wav',rootNote=str(ROOT),loNote='0',hiNote='127',loVel=str(lo),hiVel=str(hi),
                  tuning=f'{-cents/100:.3f}')      # recale chaque prise sur un La exact (880 Hz)
ET.indent(root); ET.ElementTree(root).write(OUT+'/A440_Velocity.dspreset',encoding='UTF-8',xml_declaration=True)
