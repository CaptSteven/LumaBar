from pathlib import Path
from struct import pack
import sys

def block(code, data):
    return code.encode('ascii') + pack('>I', len(data) + 8) + data

chunks = []
for size, normal, retina in [(16,'icp4','ic11'),(32,'icp5','ic12'),(128,'ic07','ic13'),(256,'ic08','ic14'),(512,'ic09','ic10')]:
    for code, suffix in [(normal,''),(retina,'@2x')]:
        file = Path('build/AppIcon.iconset')/f'icon_{size}x{size}{suffix}.png'
        chunks.append(block(code,file.read_bytes()))
Path(sys.argv[1]).write_bytes(block('icns',b''.join(chunks)))
