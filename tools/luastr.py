# Verifie qu une chaine Lua "..." ou '...' ne passe pas a la ligne (erreur "unfinished string", 6 dec.). python3 tools/luastr.py f.lua ...
import sys,re
for p in sys.argv[1:]:
    s=open(p,encoding='utf-8',errors='replace').read(); i=0; n=len(s); line=1; bad=0
    while i<n:
        c=s[i]
        if c=='\n': line+=1; i+=1; continue
        if s.startswith('--',i):
            m=re.match(r'--\[(=*)\[',s[i:])
            if m:
                e=s.find(']'+m.group(1)+']',i); line+=s.count('\n',i,e); i=e+2+len(m.group(1)); continue
            e=s.find('\n',i); i=n if e<0 else e; continue
        m=re.match(r'\[(=*)\[',s[i:])
        if m:
            e=s.find(']'+m.group(1)+']',i); line+=s.count('\n',i,e); i=e+2+len(m.group(1)); continue
        if c in '"\'':
            j=i+1; st=line
            while j<n and s[j]!=c:
                if s[j]==chr(92): j+=2; continue
                if s[j]=='\n': print(p,'chaine non fermee ligne',st); bad+=1; break
                j+=1
            line+=s.count('\n',i,j); i=j+1; continue
        i+=1
    print(p, 'OK' if not bad else '%d ERREURS'%bad)
