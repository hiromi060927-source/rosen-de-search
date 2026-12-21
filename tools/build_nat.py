import json, math
L=json.load(open('/home/claude/dl/lines.json'));S=json.load(open('/home/claude/dl/stations.json'))
old=json.load(open('/home/claude/app/data.json'))
oldids=set(l[0] for l in old)
by={}
for g in S:
    for s in g['stations']:
        by.setdefault(s['ekidata_line_id'],[]).append(s)
def d(a,b):
    return math.hypot((a[1]-b[1])*111, (a[2]-b[2])*91)
def plen(p): return sum(d(p[i],p[i+1]) for i in range(len(p)-1))
def reinsert(pts):
    # farthest pair as ends, then cheapest insertion
    best=None
    for i in range(len(pts)):
        for j in range(i+1,len(pts)):
            x=d(pts[i],pts[j])
            if best is None or x>best[0]: best=(x,i,j)
    if not best: return pts
    path=[pts[best[1]],pts[best[2]]];rest=[p for k,p in enumerate(pts) if k not in (best[1],best[2])]
    for p in rest:
        bi,bc=0,1e18
        for k in range(len(path)+1):
            if k==0: c=d(p,path[0])
            elif k==len(path): c=d(path[-1],p)
            else: c=d(path[k-1],p)+d(p,path[k])-d(path[k-1],path[k])
            if c<bc: bc,bi=c,k
        path.insert(bi,p)
    return path
out=list(old); used=0; stats=[0,0]
for l in L:
    lid=l['ekidata_id']
    if lid in oldids or lid not in by: continue
    ss=sorted(by[lid],key=lambda s:int(s['ekidata_id']))
    pts=[[s['name_kanji'],round(s['lat'],5),round(s['lon'],5)] for s in ss]
    # drop exact duplicate names next to each other
    if len(pts)<2: continue
    a=pts; b=reinsert(pts) if len(pts)<=120 else pts
    if plen(a)<=plen(b)*1.3: stats[0]+=1; seq=a
    else: stats[1]+=1; seq=b
    nm=l['name_kanji']
    if nm=='名古屋市営地下鉄東山線' and seq[0][0] in ('岡山駅前','東山'): nm='岡山電気軌道東山本線'
    out.append([lid,nm,seq])
json.dump(out,open('/home/claude/app/data_nat.json','w'),ensure_ascii=False,separators=(',',':'))
print("lines",len(out),"stations",sum(len(x[2]) for x in out),"idsort",stats[0],"reinsert",stats[1])
import os;print(os.path.getsize('/home/claude/app/data_nat.json'))
