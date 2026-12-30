"""Sums up GAME lines from tests/sim.gd."""
import re, sys, collections
g=[l for l in sys.stdin if l.startswith(('GAME','FAIL'))]
how=collections.Counter(); civ=collections.Counter(); sk=collections.Counter(); at=[]; worst=0; caps=0; fallen=0
for l in g:
    if l.startswith('FAIL'): print(l.strip()); continue
    how[re.search(r'how=(\w+)',l)[1]]+=1; civ[re.search(r'win=(\w+)',l)[1]]+=1; sk[re.search(r'skill=(\d)',l)[1]]+=1
    m=re.search(r'"alltech":(\d+)',l); at.append(int(m[1]) if m else None); worst=max(worst,int(re.search(r'worst=(\d+)',l)[1]))
    caps+=int(re.search(r'captured":(\d+)',l)[1]); fallen+=int(re.search(r'fallen":(\d+)',l)[1])
avg=collections.defaultdict(list); cs=collections.defaultdict(list)
for l in g:
    for m in re.finditer(r'(\w+)(\*\d)?:(\d+)/(\d+)c',l): avg[m[2] or m[1]].append(int(m[3])); cs[m[2] or m[1]].append(int(m[4]))
print('average score (cities):',{k:f'{sum(v)//len(v)} ({sum(cs[k])/len(v):.1f})' for k,v in sorted(avg.items())})
n=sum(how.values()); print(f'{n} games; endings {dict(how)}; winners {dict(civ)}; winner skill {dict(sk)}; first full tree at {at}; cities taken {caps}; peoples fallen {fallen}; slowest turn {worst} ms')
