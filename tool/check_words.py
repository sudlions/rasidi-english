import collections,sys,os
order=['general','feelings','daily','business','tech','health','science','law','society','education','environment','media','phrasal']
seen={};lv=collections.Counter();dom=collections.Counter();bad=[];dup=0
for d in order:
  for suf in ['','_2','_3','_4']:
    f=f'assets/words/{d}{suf}.txt'
    if not os.path.exists(f): continue
    L=1
    for i,l in enumerate(open(f,encoding='utf-8')):
        l=l.strip()
        if not l: continue
        if l.startswith('##'): L=int(l[2:]);continue
        if l.startswith('#'): continue
        p=l.split('|')
        if len(p)!=4 or not all(x.strip() for x in p[:3]): bad.append((f,i,l));continue
        k=p[0].strip().lower()
        if k in seen: dup+=1;continue
        seen[k]=d; lv[L]+=1; dom[d]+=1
print('unique',len(seen),'dups skipped',dup,dict(sorted(lv.items())));print(dict(dom));print('bad',bad)
