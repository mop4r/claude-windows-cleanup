"""Reproduz corrupção silenciosa de dados em memória: lê o mesmo arquivo grande N vezes e compara o sha256,
e descomprime o mesmo bloco zlib N vezes. Numa máquina saudável todas as rodadas dão o mesmo resultado; um único
resultado diferente (ou erro de zlib) aponta para RAM ou CPU instável, não para o programa.

Uso: python -I teste_integridade.py <arquivo grande, de preferência > 1 GB> [rodadas=10]
"""
import hashlib
import sys
import time
import zlib

if len(sys.argv) < 2:
    raise SystemExit(__doc__)
arquivo = sys.argv[1]
rodadas = int(sys.argv[2]) if len(sys.argv) > 2 else 10
if not 1 <= rodadas <= 1000:
    raise SystemExit("rodadas entre 1 e 1000")

hashes = []
for i in range(rodadas):
    h = hashlib.sha256()
    t = time.time()
    with open(arquivo, "rb") as f:
        while bloco := f.read(16 * 2**20):
            h.update(bloco)
    hashes.append(h.hexdigest())
    print(f"leitura {i + 1}/{rodadas}: {h.hexdigest()[:16]} ({time.time() - t:.1f} s)", flush=True)

# zlib: comprime 256 MB pseudo-aleatórios compressíveis uma vez e descomprime várias vezes (é o que o git faz)
base = (bytes(range(256)) * 4096 + b"conversa " * 50000)
dados = base * (256 * 2**20 // len(base))
ref = hashlib.sha256(dados).hexdigest()
comp = zlib.compress(dados, 6)
erros_zlib = 0
for i in range(rodadas):
    try:
        if hashlib.sha256(zlib.decompress(comp)).hexdigest() != ref:
            erros_zlib += 1
            print(f"zlib {i + 1}: RESULTADO DIFERENTE", flush=True)
    except zlib.error as e:
        erros_zlib += 1
        print(f"zlib {i + 1}: ERRO {e}", flush=True)

diferentes = len(set(hashes))
print(f"\nleituras: {diferentes} hash(es) distinto(s) em {rodadas}; zlib: {erros_zlib} erro(s) em {rodadas}")
print("RESULTADO: " + ("SAUDÁVEL nesta rodada" if diferentes == 1 and erros_zlib == 0 else "CORRUPÇÃO REPRODUZIDA (hardware)"))
sys.exit(0 if diferentes == 1 and erros_zlib == 0 else 1)
