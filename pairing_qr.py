"""Offline QR for ASCII pairing URLs: version 4-L, byte mode, mask 0."""
import struct
import sys
import zlib
from pathlib import Path


def mul(a, b):
    v = 0
    while b:
        if b & 1:
            v ^= a
        a <<= 1
        if a & 256:
            a ^= 0x11D
        b >>= 1
    return v


def matrix(text):
    payload = text.encode('ascii')
    if len(payload) > 78:
        raise ValueError('Pairing URL too long')
    bits = '0100' + format(len(payload), '08b') + ''.join(format(b, '08b') for b in payload)
    bits += '0' * min(4, 640 - len(bits))
    bits += '0' * (-len(bits) % 8)
    data = [int(bits[i:i+8], 2) for i in range(0, len(bits), 8)]
    data += [0xEC if i % 2 == 0 else 0x11 for i in range(80-len(data))]
    gen = [1]
    root = 1
    for _ in range(20):
        g = [0] * (len(gen)+1)
        for i, x in enumerate(gen):
            g[i] ^= x
            g[i+1] ^= mul(x, root)
        gen = g
        root = mul(root, 2)
    rem = data + [0]*20
    for i in range(80):
        factor = rem[i]
        for j, x in enumerate(gen):
            rem[i+j] ^= mul(x, factor)
    stream = ''.join(format(b, '08b') for b in data+rem[-20:]) + '0'*7
    n = 33
    m = [[None]*n for _ in range(n)]
    for cy, cx in [(3,3),(3,n-4),(n-4,3)]:
        for y in range(-4,5):
            for x in range(-4,5):
                if 0 <= cy+y < n and 0 <= cx+x < n:
                    m[cy+y][cx+x] = int(max(abs(x),abs(y)) in (0,1,3))
    for y in range(-2,3):
        for x in range(-2,3):
            m[26+y][26+x] = int(max(abs(x),abs(y)) != 1)
    for i in range(8,n-8):
        m[6][i] = m[i][6] = int(i%2 == 0)
    fmt = 0x77C4
    for i in range(15):
        bit = (fmt >> i) & 1
        m[i if i<6 else i+1 if i<8 else n-15+i][8] = bit
        m[8][n-i-1 if i<8 else 7 if i==8 else 14-i] = bit
    m[n-8][8] = 1
    k = 0
    up = True
    x = n-1
    while x>0:
        if x==6: x-=1
        for y in (range(n-1,-1,-1) if up else range(n)):
            for col in (x,x-1):
                if m[y][col] is None:
                    m[y][col] = int(stream[k]) ^ int((y+col)%2==0)
                    k+=1
        up = not up
        x-=2
    assert k == len(stream)
    return m


def write_png(text, path):
    m = matrix(text)
    scale, border = 10, 4
    width = (len(m)+2*border)*scale
    blank = bytes([255])*width
    rows = [blank]*(border*scale)
    for row in m:
        line = bytes([255])*(border*scale) + b''.join(bytes([0 if v else 255])*scale for v in row) + bytes([255])*(border*scale)
        rows.extend([line]*scale)
    rows.extend([blank]*(border*scale))
    def chunk(kind, data):
        return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data)&0xffffffff)
    Path(path).write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',width,width,8,0,0,0,0))+chunk(b'IDAT',zlib.compress(b''.join(b'\0'+r for r in rows)))+chunk(b'IEND',b''))


if __name__ == '__main__':
    # URL via stdin, never a process argument or internet request.
    write_png(sys.stdin.read().strip(), sys.argv[1])
