import os
KEYS=sorted(f[:-4] for f in os.listdir('/home/claude/lib/th'))
REPO='/home/claude/ricarti-drywall-website/images/'
def find(q):
    if q.startswith('repo:'): return ('repo',q[5:])
    m=[k for k in KEYS if k.startswith(q[:3]) and q[3:] in k]
    assert len(m)>=1, q
    return ('lib',m[0])
def thumb(q):
    t,k=find(q)
    return (REPO+k+'.jpg') if t=='repo' else f'/home/claude/lib/th/{k}.jpg'
def full(q):
    t,k=find(q)
    return (REPO+k+'.jpg') if t=='repo' else f'/home/claude/lib/full/{k}.jpg'
