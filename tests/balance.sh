#!/bin/sh
# Many 21-day runs per strategy, one summary line each. Usage: balance.sh [styles]
cd "$(dirname "$0")/.."; export G=/d/tools/godot-4.8/Godot_v4.8-stable_win64_console.exe
for s in ${*:-momo tea noodles all cafe bhatti bar}; do for n in 1 2 3 4 5 6 7 8; do echo $s:$n; done; done |
	xargs -P 12 -I{} sh -c 'timeout 55 $G --headless --path . -s tests/run_tests.gd -- {} 2>&1 | grep -E "^[a-z]+ +[0-9]+:"' |
	python -c '
import sys,re,collections
d=collections.defaultdict(list)
for l in sys.stdin:
    m=re.match(r"(\w+) +(\d+):",l); days=[(int(a),int(b),int(c)) for a,b,c in re.findall(r" (\d+)/(\d+):(-?\d+)",l)]
    d[m[1]].append((sum(x[2] for x in days),"EVICTED" in l,int(re.search(r"loan left (\d+)",l)[1]),sum(x[0] for x in days)/sum(x[1] for x in days),int(re.findall(r"cash (-?\d+)",l)[-1]),re.search(r"\(([^()]*)\)$",l.strip())[1],[sum(x[2] for x in days[w*7:w*7+7]) for w in range(len(days)//7)]))
for k,v in d.items():
    n=len(v)
    if n<8: print("ONLY",n,"RUNS FINISHED")
    print(f"{k:8} runs {n}  profit before rent {sum(x[0] for x in v)/n:6.0f} (worst {min(x[0] for x in v)})  evicted {sum(x[1] for x in v)}  loan cleared {sum(x[2]==0 for x in v)}  served {sum(x[3] for x in v)/n:.0%}  end cash {sum(x[4] for x in v)/n:.0f}  {dict(collections.Counter(x[5] for x in v))}  by week {[round(sum(x[6][w] for x in v)/n) for w in range(len(v[0][6]))]}")
'
