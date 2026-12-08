# Medida repetida de proposito em tamanho_real.py, mapear_pastas.py e mapear_disco.py: com `python -I` a pasta do
# script sai do sys.path, entao um nao importa o outro, e cada um roda sozinho.
import os, sys, stat, ctypes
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
    tot = 0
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
                    tot += walk(e.path)
                else:
                    tot += alloc(e.path)
            except OSError:
                sem_acesso += 1
    return tot
for p in sys.argv[1:]:
    if os.path.isfile(p):
        v = alloc(p)
    else:
        v = walk(p)
    print(f'{v/2**30:8.2f} GB  {p}', flush=True)
if sem_acesso:
    print(f'aviso: {sem_acesso} itens sem acesso ficaram fora da soma (rode como administrador para incluir)', file=sys.stderr)
