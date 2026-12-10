#!/usr/bin/env python3
"""Assemble XTEA firmware using a small strict RV32I subset assembler; no GNU required."""
from pathlib import Path
import re

HERE=Path(__file__).resolve().parent
MASK=0xffffffff
BASE=[int(s,16) for s in (HERE/'base_rom_snapshot.mem').read_text().split()]

def assemble(source, start):
    # Strict assembler for the subset used by this firmware (actual RV32I encodings).
    labels={'legacy_poll':4,'legacy_result':53*4}; rows=[]; pc=start
    for raw in source.splitlines():
        line=raw.split('#')[0].strip()
        if not line: continue
        if line.endswith(':'):
            name=line[:-1]; assert name not in labels; labels[name]=pc; continue
        rows.append((pc,line)); pc+=4
    def reg(s):
        assert re.fullmatch(r'x([0-9]|[12][0-9]|3[01])',s),s
        return int(s[1:])
    def imm(s,bits):
        n=int(s,0); assert -(1<<(bits-1))<=n<(1<<(bits-1)),s
        return n&((1<<bits)-1)
    def jal(rd,off):
        assert off%4==0 and -(1<<20)<=off<(1<<20)
        u=off&0x1fffff
        return ((u>>20)<<31)|(((u>>1)&1023)<<21)|(((u>>11)&1)<<20)|(((u>>12)&255)<<12)|(rd<<7)|0x6f
    words=[]
    for pc,line in rows:
        p=re.split(r'[,\s()]+',line.strip(')')); op=p[0]
        if op in ('add','sub','xor','sll','srl'):
            f3={'add':0,'sub':0,'xor':4,'sll':1,'srl':5}[op]; d,a,b=map(reg,p[1:]); w=((32 if op=='sub' else 0)<<25)|(b<<20)|(a<<15)|(f3<<12)|(d<<7)|0x33
        elif op in ('addi','andi'):
            d,a=map(reg,p[1:3]); n=imm(p[3],12); w=(n<<20)|(a<<15)|((7 if op=='andi' else 0)<<12)|(d<<7)|0x13
        elif op in ('lw','sw','jalr'):
            d=reg(p[1]); n=imm(p[2],12); a=reg(p[3]);
            if op=='sw': w=((n>>5)<<25)|(d<<20)|(a<<15)|(2<<12)|((n&31)<<7)|0x23
            else: w=(n<<20)|(a<<15)|((2 if op=='lw' else 0)<<12)|(d<<7)|(3 if op=='lw' else 0x67)
        elif op=='lui':
            n=int(p[2],0); assert 0<=n<1<<20; w=(n<<12)|(reg(p[1])<<7)|0x37
        elif op in ('beq','bne'):
            a,b=map(reg,p[1:3]); n=labels[p[3]]-pc; assert n%4==0 and -4096<=n<4096; n&=8191
            w=((n>>12)<<31)|(((n>>5)&63)<<25)|(b<<20)|(a<<15)|((op=='bne')<<12)|(((n>>1)&15)<<8)|(((n>>11)&1)<<7)|0x63
        elif op=='jal': w=jal(reg(p[1]),labels[p[2]]-pc)
        else: raise ValueError(line)
        words.append(w)
    return words,labels,jal

def build(old):
    assert len(old)==256 and old[:len(BASE)]==BASE and all(w==0x13 for w in old[len(BASE):]),'Unexpected legacy ROM.'
    firmware,labels,jal=assemble((HERE/'xtea_lite.S').read_text(),len(BASE)*4)
    new=old[:]; new[18]=jal(0,labels['crypto_entry']-18*4); new[len(BASE):len(BASE)+len(firmware)]=firmware
    assert len(new)==256
    return new,firmware,labels

def mem(words): return ''.join(f'{w:08x}\n' for w in words)
if __name__=='__main__':
    new,fw,labels=build(BASE+[0x13]*(256-len(BASE)))
    (HERE/'xtea_lite.mem').write_text(mem(fw)); (HERE/'program_multi_mmio.mem').write_text(mem(new))
    print(f'ROM: {len(BASE)} legacy + {len(fw)} XTEA = {len(BASE)+len(fw)}/256 words; entry 0x{labels["crypto_entry"]:X}')
