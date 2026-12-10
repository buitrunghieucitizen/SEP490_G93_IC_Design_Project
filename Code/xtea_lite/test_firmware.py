#!/usr/bin/env python3
"""Execute the actual merged machine words in an independent RV32I instruction model."""
from build_lite import BASE, build, MASK
import random
ROM,_,_=build(BASE+[0x13]*(256-len(BASE)))
KEY=[0x00010203,0x04050607,0x08090a0b,0x0c0d0e0f]
def ref_encrypt(a,b=0):
    s=0
    for _ in range(32):
        a=(a+(((((b<<4)^(b>>5))+b)&MASK)^((s+KEY[s&3])&MASK)))&MASK
        s=(s+0x9e3779b9)&MASK
        b=(b+(((((a<<4)^(a>>5))+a)&MASK)^((s+KEY[(s>>11)&3])&MASK)))&MASK
    return a,b

def sx(n,b): return n-(1<<b) if n&(1<<(b-1)) else n

def execute(ram,a,b,command=7,expected=2):
    r=[0]*32; pc=0; results=[]
    for cycles in range(100000):
        assert pc%4==0 and 0<=pc<1024,hex(pc)
        w=ROM[pc//4]; op=w&127; d=(w>>7)&31; f=(w>>12)&7; s1=(w>>15)&31; s2=(w>>20)&31; v=r[s1]; z=r[s2]; i=sx(w>>20,12); nxt=pc+4; out=None
        if op==0x37: out=w&0xfffff000
        elif op==0x17: out=pc+(w&0xfffff000)
        elif op==0x13: out={0:lambda:v+i,4:lambda:v^i,6:lambda:v|i,7:lambda:v&i}[f]()
        elif op==0x33:
            out={0:lambda:v-z if w>>30&1 else v+z,1:lambda:v<<(z&31),4:lambda:v^z,5:lambda:(sx(v,32) if w>>30&1 else v)>>(z&31),6:lambda:v|z,7:lambda:v&z}[f]()
        elif op==3:
            addr=(v+i)&MASK; assert addr%4==0
            out={0x1000:a,0x1004:b,0x1008:command,0x100c:1}.get(addr,ram.get(addr,0))
        elif op==0x23:
            addr=(v+sx(((w>>25)<<5)|d,12))&MASK; assert addr%4==0
            if addr==0x1010:
                results.append(z)
                if len(results)==expected: return tuple(results),cycles+1
            else: assert addr<512; ram[addr]=z
        elif op==0x63:
            off=sx(((w>>31)<<12)|(((w>>7)&1)<<11)|(((w>>25)&63)<<5)|(((w>>8)&15)<<1),13)
            if (v==z)==(f==0): nxt=pc+off
        elif op==0x6f:
            out=pc+4; nxt=pc+sx(((w>>31)<<20)|(((w>>12)&255)<<12)|(((w>>20)&1)<<11)|(((w>>21)&1023)<<1),21)
        elif op==0x67: out=pc+4; nxt=(v+i)&MASK&~1
        else: raise AssertionError(hex(w))
        if out is not None and d: r[d]=out&MASK
        pc=nxt
    raise AssertionError('timeout')

def pack(text):
    data=text.encode('ascii').ljust(8,b'\0')
    return int.from_bytes(data[:4],'little'),int.from_bytes(data[4:],'little')

def main():
    rng=random.Random(42)
    vectors=[pack(t) for t in ['Hieu2026','abc123','000Abc','123456','A','a','12345678']]
    vectors += [(0,0),(MASK,MASK),(0,0x80000000),(0x80000000,0)]
    vectors += [(rng.getrandbits(32),rng.getrandbits(32)) for _ in range(500)]
    for a,b in vectors:
        ram={44:123,352:456,508:789}; saved=ram.copy()
        c,n=execute(ram,a,b,7); assert c==ref_encrypt(a,b),(a,b,c)
        assert execute(ram,*c,0)[0]==(a,b)
        assert ram==saved
    print(f'PASS {len(vectors)} blocks x 2 = {len(vectors)*2} machine code encrypt/decrypt runs; no RAM modifications')
    for op,a,b,result in [(1,15,3,18),(2,15,3,12),(3,15,3,45),(4,10,0,55),(5,10,0,55),(6,0,0,20)]:
        assert execute({},a,b,op,1)[0]==(result,),op
    print('PASS legacy ADD/SUB/MUL/SUM/FIB/TEST20 firmware')
    for t in ['Hieu2026','abc123','000Abc','A','a']:
        a,b=pack(t); (lo,hi),n=execute({},a,b,7)
        print(f'{t}: CIPHER=0x{hi:08X} 0x{lo:08X} ({n} interpreted instructions)')
if __name__=='__main__':main()
