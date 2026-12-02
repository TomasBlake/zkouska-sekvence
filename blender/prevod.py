"""Převod vykreslených PNG na WebP a manifest pro web. Spuštění: python prevod.py <sada> [kvalita]"""
import json, os, subprocess, sys

sada = sys.argv[1]
kvalita = sys.argv[2] if len(sys.argv) > 2 else '78'
zdroj, cil = f'render/{sada}', f'web/frames/{sada}'
os.makedirs(cil, exist_ok=True)
soubory = sorted(f for f in os.listdir(zdroj) if f.endswith('.png'))
vystup, celkem = [], 0
for f in soubory:
    w = f[:-4] + '.webp'
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', f'{zdroj}/{f}', '-c:v', 'libwebp',
                    '-quality', kvalita, '-compression_level', '6', f'{cil}/{w}'], check=True)
    celkem += os.path.getsize(f'{cil}/{w}')
    vystup.append(w)
json.dump({'pocet': len(vystup), 'soubory': vystup, 'celkemB': celkem}, open(f'{cil}/manifest.json', 'w'))
print(sada, len(vystup), 'snímků', round(celkem / 1048576, 2), 'MB', 'průměr', round(celkem / max(1, len(vystup)) / 1024, 1), 'kB')
