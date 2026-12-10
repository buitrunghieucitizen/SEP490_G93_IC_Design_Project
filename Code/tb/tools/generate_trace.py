#!/usr/bin/env python3
"""Golden TEST20 execution trace for tb_isa20_trace.v.
Independent instruction semantics, adapted from the project's verify_iss.py.
No RTL output is used. All output fields are hexadecimal (including rd/slot).
"""
import argparse
import re
import subprocess
import sys
import tempfile
from pathlib import Path

CODE = Path(__file__).resolve().parents[2]
MASK = 0xffffffff
ISA = 'ADD SUB AND OR XOR SLL SRL SRA ADDI ANDI ORI XORI SW LW BEQ BNE JAL JALR LUI AUIPC'.split()
R = {(0,0):'ADD',(32,0):'SUB',(0,7):'AND',(0,6):'OR',(0,4):'XOR',(0,1):'SLL',(0,5):'SRL',(32,5):'SRA'}
I = {0:'ADDI',7:'ANDI',6:'ORI',4:'XORI'}
MMIO = {0x1000:0, 0x1004:0, 0x1008:6, 0x100c:1, 0x1010:0}

def require(condition, message):
    if not condition:
        raise ValueError(message)

def sext(x, bits):
    return x - (1 << bits) if x & (1 << (bits-1)) else x

def read_rom(path):
    tokens = Path(path).read_text(encoding='utf-8').split()
    require(0 < len(tokens) <= 256 and all(re.fullmatch(r'[0-9a-fA-F]{8}', t) for t in tokens), 'ROM must contain 1..256 eight-digit hex words')
    return [int(t,16) for t in tokens] + [0x13]*(256-len(tokens))

def generate(rom, expected=20):
    regs = [0]*32
    ram = {}
    pc = 0
    trace = []
    covered = set()
    for step in range(4000):  # TB watchdog is 100 us at 50 MHz; 4000 is below it
        require(pc % 4 == 0 and 0 <= pc < 1024, f'Invalid PC {pc:08x}')
        w = rom[pc//4]
        op, f3, f7 = w&127, (w>>12)&7, w>>25
        rd, rs1, rs2 = (w>>7)&31, (w>>15)&31, (w>>20)&31
        a,b = regs[rs1], regs[rs2]
        nxt, val, sw, addr, data, result = pc+4, None, 0, 0, 0, 0
        if op == 0x33:
            cmd = R[(f7,f3)]
            val = {'ADD':lambda:a+b,'SUB':lambda:a-b,'AND':lambda:a&b,'OR':lambda:a|b,'XOR':lambda:a^b,'SLL':lambda:a<<(b&31),'SRL':lambda:a>>(b&31),'SRA':lambda:sext(a,32)>>(b&31)}[cmd]()
        elif op == 0x13:
            cmd = I[f3]; imm = sext(w>>20,12)
            val = {'ADDI':lambda:a+imm,'ANDI':lambda:a&imm,'ORI':lambda:a|imm,'XORI':lambda:a^imm}[cmd]()
        elif op in (0x37,0x17):
            cmd = 'LUI' if op==0x37 else 'AUIPC'
            val = (w&0xfffff000) + (pc if op==0x17 else 0)
        elif op == 0x03:
            require(f3==2,'Unsupported load'); cmd='LW'
            address = (a+sext(w>>20,12))&MASK
            require(address%4==0,'Misaligned load')
            if address in MMIO: val=MMIO[address]
            else:
                require(address<512 and address in ram, f'Invalid or uninitialized RAM read {address:08x}')
                val=ram[address]
        elif op == 0x23:
            require(f3==2,'Unsupported store'); cmd='SW'
            sw=1; addr=(a+sext(((w>>25)<<5)|((w>>7)&31),12))&MASK; data=b
            require(addr%4==0,'Misaligned store')
            if addr==0x1010: result=1
            else:
                require(addr<512,f'Unexpected store {addr:08x}')
                ram[addr]=data
        elif op == 0x63:
            cmd={0:'BEQ',1:'BNE'}[f3]
            imm=sext(((w>>31)<<12)|(((w>>7)&1)<<11)|(((w>>25)&63)<<5)|(((w>>8)&15)<<1),13)
            if (a==b)==(f3==0): nxt=pc+imm
        elif op == 0x6f:
            cmd='JAL'; val=pc+4
            nxt=pc+sext(((w>>31)<<20)|(((w>>12)&255)<<12)|(((w>>20)&1)<<11)|(((w>>21)&1023)<<1),21)
        elif op == 0x67:
            require(f3==0,'Unsupported JALR'); cmd='JALR'; val=pc+4
            nxt=(a+sext(w>>20,12))&0xfffffffe
        else: raise ValueError(f'Unknown opcode {op:02x} at PC {pc:08x}')
        nxt &= MASK
        require(nxt%4==0 and nxt<1024, f'Invalid next PC {nxt:08x}')
        erd = rd if val is not None and rd else 0
        wb = val&MASK if erd else 0
        if erd: regs[erd]=wb
        covered.add(cmd)
        trace.append((pc,w,nxt,erd,wb,sw,addr,data,result,ISA.index(cmd)))
        pc=nxt
        if result:
            require(data==(expected&MASK), f'TEST20 returned {sext(data,32)}, expected {expected}')
            if expected==20:
                require(covered==set(ISA),f'Missing coverage {set(ISA)-covered}')
                require(ram.get(0)==8 and ram.get(4)==2,'Wrong TEST20 RAM contents')
            return trace, covered
    raise ValueError('No MMIO result before reference timeout')

def write_trace(path, trace):
    path=Path(path); path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(''.join(' '.join(f'{v:08x}' for v in row)+'\n' for row in trace),encoding='ascii')

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--rom',type=Path,default=CODE/'src/program_multi_mmio.mem',help='ROM used by RTL')
    p.add_argument('--trace',type=Path,default=CODE/'tb/vectors/expected_trace.txt')
    p.add_argument('--rom-only',action='store_true',help='Skip rebuilding/compared assembly (for an already verified ROM)')
    args=p.parse_args()
    rom=read_rom(args.rom)
    if not args.rom_only:
        with tempfile.TemporaryDirectory() as tmp:
            built=Path(tmp)/'built.mem'
            subprocess.run([sys.executable,str(CODE/'tb/tools/asm20.py'),str(CODE/'v2/programs/MULTIPROGRAM.S'),str(built)],check=True)
            expected_rom=read_rom(built)
            if expected_rom != rom and (CODE / 'xtea_lite' / 'build_lite.py').is_file():
                sys.path.insert(0,str(CODE / 'xtea_lite'))
                from build_lite import build
                expected_rom,_,_=build(expected_rom)
            require(expected_rom==rom,'Assembly/RTL ROM mismatch; refusing to generate a stale trace')
        print('PASS assembler/RTL ROM match (256 words including padding)')
    trace,covered=generate(rom)
    # Negative control: same intentional corruption as the existing verify_iss.py.
    broken=rom.copy(); matches=[i for i,w in enumerate(broken) if w==0x002091b3]
    require(len(matches)==1,'Expected unique TEST20 SLL instruction')
    broken[matches[0]]=0x0020d1b3
    negative,_=generate(broken,expected=-6)
    require(negative[-1][7]==0xfffffffa,'Negative control failed')
    write_trace(args.trace,trace)
    print(f'PASS golden model: {len(trace)} steps, {len(covered)}/20 instruction types, mask=fffff, result=20')
    print('PASS negative control: SLL->SRL returns -6')
    print(f'Trace written: {args.trace}')
    print('NOTE: Python reference only; run RTL testbenches for hardware verification.')

if __name__=='__main__':
    main()
