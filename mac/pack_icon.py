from pathlib import Path
import struct
def chunk(name,data):
    return name.encode()+struct.pack(">I",len(data)+8)+data
icons=Path("build/AppIcon.iconset")
parts=[]
for size,lo,hi in [(16,"icp4","ic11"),(32,"icp5","ic12"),(128,"ic07","ic13"),(256,"ic08","ic14"),(512,"ic09","ic10")]:
    for tag,suffix in [(lo,""),(hi,"@2x")]:
        parts.append(chunk(tag,(icons/f'icon_{size}x{size}{suffix}.png').read_bytes()))
Path('build/AppIcon.icns').write_bytes(chunk('icns',b''.join(parts)))
