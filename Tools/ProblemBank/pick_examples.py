# Chooses the problem Learn works out for each kind, from the verified dump.
# Run after `dump`; copy the result to app/Models/LearnExamples.swift.
import json,re,collections,sys
R=collections.defaultdict(list)
for l in open('out/bank.jsonl'):
    o=json.loads(l); R[o['id']].append(o)
def score(o):
    t=o['t']+' '+o['e']; s=len(t)/40; a=o['a']
    if a in('0','1','−1'): s+=6
    if 'Nothing' in a or 'No mistake' in a: s+=8
    if re.search(r'\d/\d',a): s+=2
    if re.search(r'\d{4}',t): s+=4
    q=re.findall(r'\d+',o['t'])
    if a.strip('−') in q and 'o' not in o: s+=6                     # answer already printed in the question
    s+=2*len(re.findall(r'(?<![\d.])1(?![\d.])(?= |·|\))',t))+2*len(re.findall(r'(?<!\d)0(?!\d|\.|\w)',o['t']))
    n=[x for x in q if len(x)<3]; s+=1.5*(len(n)-len(set(n)))
    if re.search(r'· ?1(?!\d)|÷ ?1(?!\d)|/1(?!\d)|\(1\)|1²',o['e']): s+=5
    st=o['e'].split('\n')
    if len(st)<2 or len(set(st))<len(st): s+=8                       # a step that says nothing
    m=re.search(r'Cycle length (\d+)',o['e'])
    if m and int(m[1])<3: s+=8
    if re.search(r'(r = \S+) → \1',o['e']): s+=8
    if 'same radius' in o['t']: s+=8
    return s
pick={i:min(r,key=score) for i,r in R.items()}
w=open('Sources/Core/LearnExamples.swift','w')
w.write('''//
//  LearnExamples.swift
//  Algeblock
//
//  Which checked problem Learn works out for each kind. Picked by
//  Tools/ProblemBank/pick_examples.py for numbers that don't get in the way:
//  few ones or zeros hiding a step, and an answer that isn't already in the
//  question. These are held back from the bank, so none of them is ever asked.
//

enum LearnExamples {
    static let seeds: [String: Int] = [
''')
ks=sorted(pick)
for k in range(0,len(ks),6): w.write('        '+' '.join(f'"{i}": {pick[i]["s"]},' for i in ks[k:k+6])+'\n')
w.write('    ]\n}\n'); w.close(); print(len(ks))
for i in 'p2.gscale a1.lin a4.mod a4.geofind p2.qe i4.reson s2.perp p2.mixres'.split(): print(i,'|',pick[i]['t'],'|',pick[i]['a'],'|',pick[i]['e'].replace('\n',' // '))
