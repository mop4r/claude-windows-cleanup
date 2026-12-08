# Medida repetida de proposito em tamanho_real.py, mapear_pastas.py e mapear_disco.py: com `python -I` a pasta do
# script sai do sys.path, entao um nao importa o outro, e cada um roda sozinho.
import os, sys, json, stat, time, re, ctypes
from ctypes import wintypes
k = ctypes.WinDLL('kernel32', use_last_error=True)
k.GetCompressedFileSizeW.argtypes = [wintypes.LPCWSTR, ctypes.POINTER(wintypes.DWORD)]
k.GetCompressedFileSizeW.restype = wintypes.DWORD

def alloc(p):
    hi = wintypes.DWORD(0)
    lo = k.GetCompressedFileSizeW(p, ctypes.byref(hi))
    if lo == 0xFFFFFFFF and ctypes.get_last_error() != 0:
        return 0
    return (hi.value << 32) + lo

sem_acesso = 0  # pastas e arquivos que não deu para ler: o total sai menor, e isso é avisado no fim


def walk(path):
    global sem_acesso
    tot, newest, n = 0, 0, 0
    try:
        it = os.scandir(path)
    except OSError:
        sem_acesso += 1
        return 0, 0, 0
    with it:
        for e in it:
            try:
                st = e.stat(follow_symlinks=False)
                if getattr(st, 'st_file_attributes', 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT:
                    continue
                if e.is_dir(follow_symlinks=False):
                    a, b, c = walk(e.path)
                    tot += a; newest = max(newest, b); n += c
                else:
                    tot += alloc(e.path); newest = max(newest, st.st_mtime); n += 1
            except OSError:
                sem_acesso += 1
    return tot, newest, n

refs = json.load(open(sys.argv[1], encoding='utf-8-sig'))
blob = '\n'.join(sum([v if isinstance(v, list) else [v] for v in refs.values() if v], [])).lower()
home = os.path.expanduser('~')
roots = [r'C:\Program Files', r'C:\Program Files (x86)', r'C:\ProgramData',
         home + r'\AppData\Local', home + r'\AppData\Roaming', home + r'\AppData\LocalLow', home]
out = []
for r in roots:
    for e in os.scandir(r):
        if not e.is_dir(follow_symlinks=False):
            continue
        try:
            if os.stat(e.path, follow_symlinks=False).st_file_attributes & stat.FILE_ATTRIBUTE_REPARSE_POINT:
                continue
        except OSError:
            continue
        if r == home and e.name == 'AppData':
            continue
        sz, newest, n = walk(e.path)
        name = e.name.lower()
        key = re.sub(r'[^a-z0-9]', '', name)
        ref = (e.path.lower() + '\\') in blob or (len(key) >= 4 and key in re.sub(r'[^a-z0-9\n]', '', blob))
        out.append((r, e.name, sz, newest, n, ref))
with open(sys.argv[2], 'w', encoding='utf-8') as f:
    for r, nm, sz, nw, n, ref in out:
        f.write(f"{r}\t{nm}\t{sz/2**20:.0f}\t{time.strftime('%Y-%m-%d', time.localtime(nw)) if nw else '-'}\t{n}\t{'REF' if ref else '---'}\n")
print(len(out))
if sem_acesso:
    print(f'aviso: {sem_acesso} itens sem acesso ficaram fora da soma (rode como administrador para incluir)', file=sys.stderr)
