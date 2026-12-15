#!/usr/bin/env python3
"""Patch the reviewed 7f6feb9 baseline only. Dry run unless --apply."""
import argparse, datetime, hashlib, re, shutil, sys
from pathlib import Path
from build_lite import BASE, build, mem
HERE=Path(__file__).resolve().parent
COMMIT='7f6feb9450e3bbd470c114055865585ab60e4875'
EXPECTED={
'Project_Capstone.gprj':'5d6a2bf2de144e6b97eec6dff83b3eb26c3602e5',
'src/isa20_interactive_parser.v':'be39bf1852fa9caf7fb141e51e7fcb7fc631ac1a',
'src/isa20_interactive_engine.v':'3489461edf6c2950b9776b8b8c027150a57ab6c4',
'src/isa20_interactive_tx.v':'47f4bbe49d568ba3e61335a1180626f8784bda09',
'src/uart_cpu_isa20_interactive_top.v':'cc038283a3d422c6ddbe567dbedf4579bc8a88e8',
'src/program_multi_mmio.mem':'a15c114fe8796c7c91a93d2d2684a7cb0910241b',
'src/Project_Capstone.cst':'b915dbc85245e30d9a6c434e935420d29505170c',
'src/FPGA_DOAN.sdc':'2b9f293076db1a9db97d7e2ba9c4233ad45107ac',
'src/datapath_isa20_interactive.v':'255d1d53fb4993f2cbaeb3ead96aa7a8aa92c1e9',
'src/program_counter.v':'7d45836dd2853089567b55a27dc6ddab133fce79',
'src/data_memory_mmio_v2.v':'03c96192c57548c42ab77c633516ccab99e95059',
'src/cpu_isa20_interactive.v':'594c0414e13cc1e36c0c0988c774ce24ee2976d2',
'src/instruction_memory.v':'afd3fca0b9e9f3f777d0ad762d6037106e2b019c',
'src/isa20_encoder.v':'7a67023735e3e13170e5387dfadc414c8f47a288',
'src/alu.v':'00adc433451a29852b0b3a1b0b164196213eab1b',
'src/control_unit.v':'dda7593671a5f933876a40bbcc540bda651bdcbe',
'src/register_file.v':'eabb95feaf471d4f177818f4da0037b95bbe12e2',
'src/immediate_gen.v':'aebfcd3838a02df8ddb974286116970dfbfe445f',
'src/uart_rx.v':'4ab04e965d1c74d0786b21eb8047e3a8952fd94e',
'src/uart_tx.v':'9cfcc324d3917965d6edaaa8fa44fbe791086c54',
'src/led7_scan_signed_595.v':'00de6a0ab45b9aae0aebb76c0654b90717e41f81',
'src/signed_result_to_bcd8.v':'bcefa00608a679659dea31c28f91ce3c0d42b456',
}

def blob_id(b):
    return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
def matches(path, expected):
    if not path.is_file(): return False
    b=path.read_bytes()
    return expected in (blob_id(b),blob_id(b.replace(b'\r\n',b'\n')))
def rep(s, old, new):
    if s.count(old)!=1: raise ValueError('Missing or ambiguous source anchor: '+repr(old[:120]))
    return s.replace(old,new,1)

def patch_engine(s):
    s=rep(s,' reg [15:0] slot_valid;\n reg stage_valid, got_low;', ' reg got_low;')
    s=rep(s,'slot_valid<=0;stage_valid<=0;got_low<=0;', 'got_low<=0;')
    start=s.index('      end else if(id>=31 && id<=35)begin')
    end=s.index('      end else if(id==28)',start)
    s=s[:start]+'''      end else if(id==31 || id==34)begin
       if(id==31 && !valid_password({b,a}))begin
        kind<=K_ERROR;done<=1;
       end else begin
        // ENC text: a=low, b=high; DEC: user enters high then low.
        crypto_op<=id;legacy_id<=(id==31)?3'd7:3'd0;
        lat_a<=(id==31)?a:b;lat_b<=(id==31)?b:a;
        got_low<=0;cycles<=0;wb<=0;value<=0;flags<=0;
        state<=RESET_CRYPTO;
       end
'''+s[end:]
    s=rep(s,'        if(crypto_op==31)stage_valid<=1;\n        if(crypto_op==32)slot_valid[lat_a[3:0]]<=1;\n','')
    assert 'slot_valid' not in s and 'stage_valid' not in s
    return s

def patch_parser(s):
    for cmd,num in [('SAVE',32),('LOAD',33),('ERASE',35)]:
        s=rep(s,f'        "{cmd}":decode={num};\n','')
    s=rep(s,'14,17,19,20,24,25,27,31,32,33,34,35:nargs=1;', '14,17,19,20,24,25,27,31:nargs=1;')
    s=rep(s,'         (command==27&&a!=20) ||\n         (command>=32&&command<=35&&a>15))','         (command==27&&a!=20))')
    return s

def patch_tx(s):
    h=b'\r\nADD SUB AND OR XOR SLL SRL SRA ADDI ANDI ORI XORI SW LW BEQ BNE JAL JALR LUI AUIPC; SUM FIB TEST20 STATUS CLEAR\r\nENC text (1-8 A-Z a-z 0-9); DEC 0xHIGH 0xLOW\r\n'
    s,n=re.subn(r' localparam \[1527:0\] help_text=1528\x27h[0-9a-fA-F]+;',f" localparam [{len(h)*8-1}:0] help_text={len(h)*8}'h{h.hex()};",s)
    if n!=1:raise ValueError('Unexpected help text')
    s=rep(s,"  3'd3:begin last=8'd190;ch=help_text[(190-index)*8+:8];end",f"  3'd3:begin last=8'd{len(h)-1};ch=help_text[({len(h)-1}-index)*8+:8];end")
    start=s.index("  3'd7:begin\n"); end=s.index(" default:begin ch=8'h0a;last=0;end endcase end",start)
    s=s[:start]+'''  3'd7:begin
   if(word==34)begin
    last=8'd8+{4'd0,password_len};
    case(index)
     0:ch=13;1:ch=10;2:ch="T";3:ch="E";4:ch="X";5:ch="T";6:ch="=";
     default:begin
      if(index<8'd7+{4'd0,password_len})ch=password_data[(index-7)*8+:8];
      else if(index==8'd7+{4'd0,password_len})ch=13;
      else ch=10;
     end
    endcase
   end else begin
    last=31;
    case(index)
     0:ch=13;1:ch=10;2:ch="C";3:ch="I";4:ch="P";5:ch="H";6:ch="E";7:ch="R";8:ch="=";
     9,20:ch="0";10,21:ch="x";19:ch=" ";30:ch=13;31:ch=10;
     default:begin
      if(index<19)ch=hx(value[(18-index)*4+:4]);
      else ch=hx(wb[(29-index)*4+:4]);
     end
    endcase
   end
  end
'''+s[end:]
    return s

def transform(project):
    failures=[n for n,h in EXPECTED.items() if not matches(project/n,h)]
    if failures:raise ValueError('Restore reviewed baseline first. Mismatch: '+', '.join(failures))
    src=project/'src'
    read=lambda n:(src/n).read_text(encoding='utf-8')
    rom=[int(x,16) for x in read('program_multi_mmio.mem').split()]
    assert rom==[int(x,16) for x in (HERE/'baseline_rom.mem').read_text().split()]
    new,fw,_=build(BASE+[0x13]*(256-len(BASE)))
    assert new[:18]==rom[:18] and new[19:len(BASE)]==rom[19:len(BASE)]
    return {'isa20_interactive_engine.v':patch_engine(read('isa20_interactive_engine.v')),
            'isa20_interactive_parser.v':patch_parser(read('isa20_interactive_parser.v')),
            'isa20_interactive_tx.v':patch_tx(read('isa20_interactive_tx.v')),
            'program_multi_mmio.mem':mem(new)}

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('root',type=Path);p.add_argument('--apply',action='store_true');a=p.parse_args()
    root=a.root.resolve();project=root/'Project_Capstone';src=project/'src';out=transform(project)
    print('PASS: 22 reviewed baseline Git blobs verified')
    print('DRY RUN OK:');print('\n'.join('  UPDATE '+n for n in out));print('256-word ROM / 128-word RAM unchanged; no I2C, EEPROM or slots')
    if not a.apply:return
    backup=root.parent/(root.name+'_backup_before_lite_'+datetime.datetime.now().strftime('%Y%m%d_%H%M%S_%f'));backup.mkdir()
    for n in out:shutil.copy2(src/n,backup/n)
    try:
        for n,s in out.items():(src/n).write_bytes(s.encode('utf-8'))
    except BaseException:
        for n in out:shutil.copy2(backup/n,src/n)
        raise
    print('APPLIED. Backup:',backup)
if __name__=='__main__':
    try:main()
    except (ValueError,OSError,AssertionError) as e:sys.exit('STOP: '+str(e))
