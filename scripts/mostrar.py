import json, sys, time
d = json.load(open(sys.argv[1], encoding='utf-8'))
s = d['sizes']
BS = chr(92)
def show(depth, minGB, prefix=''):
    for p, v in sorted(s.items(), key=lambda x: -x[1]):
        if p.rstrip(BS).count(BS) == depth and v > minGB * 2**30 and p.lower().startswith(prefix.lower()):
            print(f'{v/2**30:8.1f}  {p}')
for a in sys.argv[2:]:
    if a == 'big':
        print('--- big files')
        for sz, p, m in d['big'][:80]:
            print(f'{sz/2**30:6.1f} {time.strftime("%Y-%m-%d", time.localtime(m))} {p}')
    else:
        dep, mn, *pre = a.split(':', 2)
        print('--- depth', dep, *pre)
        show(int(dep), float(mn), pre[0] if pre else '')
