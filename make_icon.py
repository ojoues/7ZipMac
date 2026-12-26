import zlib, struct, sys

S=512
# 5x7 bitmaps
FONT={
 '7':["11111","00001","00010","00100","00100","00100","00100"],
 'z':["11111","00001","00010","00100","01000","10000","11111"],
}
def png_bytes(w,h,rows):
    raw=b''.join(b'\x00'+r for r in rows)
    def chunk(t,d):
        c=struct.pack('>I',len(d))+t+d
        return c+struct.pack('>I', zlib.crc32(t+d)&0xffffffff)
    ihdr=struct.pack('>IIBBBBB',w,h,8,6,0,0,0)
    return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',ihdr)+chunk(b'IDAT',zlib.compress(raw))+chunk(b'IEND',b'')

rows=[]
scale=26
text="7z"
tw=(5*len(text)+2)*scale  # approx with gap
x0=(S-tw)//2
y0=(S-7*scale)//2
for y in range(S):
    row=bytearray()
    for x in range(S):
        # vertical gradient dark blue
        t=y/S
        r=int(30+20*t); g=int(90+40*t); b=int(170-30*t)
        # rounded corners alpha approximation
        a=255
        cx=cy=min(x,y,S-1-x,S-1-y)
        if cx<40 and cy<40 and (40-cx)**2+(40-cy)**2>40**2: a=0
        # letters white
        lx,ly=x-x0,y-y0
        if 0<=ly<S and 0<=lx<tw:
            gy=ly//scale; gx_total=lx//scale
            # each glyph 5 cols +1 gap
            gi=gx_total//6; col=gx_total%6
            if gi<len(text) and col<5 and gy<7:
                if FONT[text[gi]][gy][col]=='1': r,g,b=255,255,255
        row+=bytes((r,g,b,a))
    rows.append(bytes(row))
png=png_bytes(S,S,rows)
out=sys.argv[1] if len(sys.argv)>1 else 'AppIcon.icns'
# icns with ic09 (512x512 png)
body=struct.pack('>I',len(png)+8)+b'ic09'+png
with open(out,'wb') as f:
    f.write(b'icns'+struct.pack('>I',len(body)+8)+body)
png_out=out.rsplit('.',1)[0]+'.png'
with open(png_out,'wb') as f: f.write(png)
print('wrote',out,png_out)
