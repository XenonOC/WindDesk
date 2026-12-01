from pathlib import Path
import zlib

root = Path(__file__).resolve().parents[1]
files = sorted((root / 'WindDesk').rglob('*.lua')) + [root / 'init.lua']
rows = ['WDI1']
for path in files:
    data = path.read_bytes()
    rows.append(f'{len(data)} {zlib.adler32(data):08x} {path.relative_to(root).as_posix()}')
(root / 'manifest.txt').write_bytes(('\n'.join(rows) + '\n').encode('ascii'))
print(f'{len(files)} files, {sum(p.stat().st_size for p in files)} bytes')
