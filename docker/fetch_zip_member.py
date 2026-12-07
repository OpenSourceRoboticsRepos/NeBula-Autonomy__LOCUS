#!/usr/bin/env python3
"""Extract one member of a zip file hosted on Google Drive using HTTP range requests (only the
member's bytes are transferred), verifying size and CRC32.
usage: fetch_zip_member.py <drive_file_id> <member> <out_file>
       fetch_zip_member.py --list <drive_file_id>"""
import sys, os, io, zipfile, zlib, struct, urllib.request
class HF(io.RawIOBase):
    def __init__(s, url):
        s.url=url; s.pos=0
        r=urllib.request.urlopen(urllib.request.Request(url,headers={'Range':'bytes=0-0'}))
        s.size=int(r.headers['Content-Range'].split('/')[1])
    def seekable(s): return True
    def readable(s): return True
    def tell(s): return s.pos
    def seek(s,o,w=0):
        s.pos = o if w==0 else (s.pos+o if w==1 else s.size+o); return s.pos
    def read(s,n=-1):
        if n<0: n=s.size-s.pos
        if n==0 or s.pos>=s.size: return b''
        e=min(s.pos+n,s.size)-1
        d=urllib.request.urlopen(urllib.request.Request(s.url,headers={'Range':f'bytes={s.pos}-{e}'})).read()
        s.pos+=len(d); return d
    def readinto(s,b):
        d=s.read(len(b)); b[:len(d)]=d; return len(d)

if sys.argv[1] == '--list':
    z = zipfile.ZipFile(HF("https://drive.usercontent.google.com/download?id=%s&export=download&confirm=t" % sys.argv[2]))
    for i in z.infolist(): print(i.file_size, i.filename)
    sys.exit(0)
fid, member, out = sys.argv[1:4]
url = f"https://drive.usercontent.google.com/download?id={fid}&export=download&confirm=t"
f = HF(url); z = zipfile.ZipFile(f); i = z.getinfo(member)
f.seek(i.header_offset); h = f.read(30)
n, e = struct.unpack('<HH', h[26:30])
start = i.header_offset + 30 + n + e
end = start + i.compress_size - 1
r = urllib.request.urlopen(urllib.request.Request(url, headers={'Range': f'bytes={start}-{end}'}))
d = zlib.decompressobj(-15) if i.compress_type == 8 else None
assert i.compress_type in (0, 8), i.compress_type
crc = 0; tot = 0
with open(out + '.part', 'wb') as o:
    while True:
        c = r.read(1 << 22)
        if not c: break
        if d: c = d.decompress(c)
        crc = zlib.crc32(c, crc); tot += len(c); o.write(c)
    if d:
        c = d.flush(); crc = zlib.crc32(c, crc); tot += len(c); o.write(c)
assert tot == i.file_size and crc == i.CRC, (tot, i.file_size, crc, i.CRC)
os.rename(out + '.part', out); print('OK', out, tot)
