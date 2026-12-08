"""Mapeia o tamanho REAL (alocado) das pastas até uma profundidade e lista os arquivos > 500 MB.

Uso: python -I mapear_disco.py <raiz> <profundidade> <saida.json>
Depois: python -I mostrar.py <saida.json> 1:0.5 2:1.5 3:2:C:\\Users big
"""
import os, sys, stat, json, ctypes
from ctypes import wintypes

k = ctypes.WinDLL('kernel32', use_last_error=True)
k.GetCompressedFileSizeW.argtypes = [wintypes.LPCWSTR, ctypes.POINTER(wintypes.DWORD)]
k.GetCompressedFileSizeW.restype = wintypes.DWORD


def alocado(p, aparente):
    # arquivo esparso ou comprimido ocupa menos que o st_size
    hi = wintypes.DWORD(0)
    lo = k.GetCompressedFileSizeW(p, ctypes.byref(hi))
    if lo == 0xFFFFFFFF and ctypes.get_last_error() != 0:
        return aparente
    return (hi.value << 32) + lo


root, maxdepth, out = sys.argv[1], int(sys.argv[2]), sys.argv[3]
sizes, big = {}, []
sem_acesso = 0  # pastas e arquivos que não deu para ler: o total sai menor, e isso é avisado no fim


def walk(path, depth):
    global sem_acesso
    total = 0
    try:
        it = os.scandir(path)
    except OSError:
        sem_acesso += 1
        return 0
    with it:
        for e in it:
            try:
                st = e.stat(follow_symlinks=False)
                if getattr(st, 'st_file_attributes', 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT:
                    continue
                if e.is_dir(follow_symlinks=False):
                    total += walk(e.path, depth + 1)
                else:
                    a = alocado(e.path, st.st_size)
                    total += a
                    if a > 500 * 2**20:
                        big.append((a, e.path, st.st_mtime))
            except OSError:
                sem_acesso += 1
    if depth <= maxdepth:
        sizes[path] = total
    return total


walk(root, 0)
with open(out, 'w', encoding='utf-8') as f:
    json.dump({'sizes': sizes, 'big': sorted(big, reverse=True)}, f)
print(f'{len(sizes)} pastas, {len(big)} arquivos grandes -> {out}')
if sem_acesso:
    print(f'aviso: {sem_acesso} itens sem acesso ficaram fora da soma (rode como administrador para incluir)', file=sys.stderr)
