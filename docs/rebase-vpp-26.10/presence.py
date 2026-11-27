import sys, os, re
root = sys.argv[1]
for path in sys.argv[2:]:
    txt = open(path, encoding='utf-8', errors='replace').read()
    files = {}
    cur = None
    for line in txt.splitlines():
        if line.startswith('diff --git'):
            cur = line.split()[3][2:]
            files[cur] = {'add': [], 'del': []}
        elif cur and line.startswith('+') and not line.startswith('+++'):
            s = line[1:].strip()
            if len(s) > 10 and not s.startswith(('//', '/*', '*')):
                files[cur]['add'].append(s)
        elif cur and line.startswith('-') and not line.startswith('---'):
            s = line[1:].strip()
            if len(s) > 10 and not s.startswith(('//', '/*', '*')):
                files[cur]['del'].append(s)
    out = []
    for f, d in files.items():
        fp = os.path.join(root, f)
        if not os.path.exists(fp):
            out.append(f"{f}: ABSENT")
            continue
        body = open(fp, encoding='utf-8', errors='replace').read()
        norm = re.sub(r'\s+', ' ', body)
        a = sum(1 for s in d['add'] if re.sub(r'\s+', ' ', s) in norm)
        r = sum(1 for s in d['del'] if re.sub(r'\s+', ' ', s) in norm)
        out.append(f"{f}: +{a}/{len(d['add'])} présents, -{r}/{len(d['del'])} encore là")
    print(os.path.basename(path)[:60], '||', ' ; '.join(out))
