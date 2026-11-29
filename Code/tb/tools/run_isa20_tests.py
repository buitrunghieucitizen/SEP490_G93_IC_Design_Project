#!/usr/bin/env python3
"""Run original ISA20 testbenches with reproducible logs and golden trace."""
import argparse
from pathlib import Path
import subprocess
import sys
import shutil
import re

CODE=Path(__file__).resolve().parents[2]
TB=CODE/'tb'

def run(args,cwd,log):
    print('>',subprocess.list2cmdline([str(a) for a in args]),flush=True)
    with log.open('w',encoding='utf-8') as f:
        proc=subprocess.Popen([str(a) for a in args],cwd=cwd,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,encoding='utf-8',errors='replace')
        for line in proc.stdout:
            print(line,end='',flush=True); f.write(line)
        status=proc.wait()
    if status: raise RuntimeError(f'Exit {status}; see {log}')
    return log.read_text(encoding='utf-8')

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--rtl-root',type=Path,default=CODE,help='Directory containing src/ (Code or Project_Capstone)')
    p.add_argument('--iverilog',default='iverilog');p.add_argument('--vvp',default='vvp')
    p.add_argument('--real-uart',action='store_true',help='Also test at board baud 115200')
    args=p.parse_args()
    root=args.rtl_root.resolve(); src=root/'src'
    out=root/'out/isa20_interactive'; out.mkdir(parents=True,exist_ok=True)
    for cmd in (args.iverilog,args.vvp):
        if not shutil.which(cmd) and not Path(cmd).is_file(): raise SystemExit(f'Executable not found: {cmd}')
    rom=src/'program_multi_mmio.mem'; trace=TB/'vectors/expected_trace.txt'
    required=['alu','control_unit','register_file','pc','instruction_memory','immediate_gen','data_memory_mmio_v2','datapath_mmio_v2','cpu_mmio_v2_top','datapath_isa20_interactive','cpu_isa20_interactive','isa20_encoder','isa20_interactive_engine','isa20_interactive_parser','isa20_interactive_tx','uart_rx','uart_tx','signed_result_to_bcd8','led7_scan_signed_595','uart_cpu_isa20_interactive_top']
    hdl=sorted(src.glob('*.v'))
    for name in required:
        if not (src/(name+'.v')).is_file(): raise SystemExit(f'Missing RTL: {name}.v')
    run([sys.executable,TB/'tools/generate_trace.py','--rom',rom,'--trace',trace],root,out/'generate_trace.log')
    tests=[('tb_isa20_trace',False),('tb_isa20_interactive_cpu',False),('tb_isa20_interactive_parser',False),('tb_isa20_interactive_uart',False)]
    if args.real_uart: tests.append(('tb_isa20_interactive_uart',True))
    for top,real in tests:
        name=top+('_real' if real else ''); binary=out/(name+'.vvp')
        compile_args=[args.iverilog,'-g2012','-Wall','-I',TB,'-s',top,'-o',binary]
        if real: compile_args+=['-P',f'{top}.REAL_UART=1']
        run(compile_args+hdl+[TB/(top+'.v')],root,out/(name+'.compile.log'))
        sim=[args.vvp,binary]
        if top=='tb_isa20_trace': sim += [f'+ROM={rom}',f'+TRACE={trace}',f'+VCD={out / "trace.vcd"}']
        log=run(sim,root,out/(name+'.log'))
        if not re.search(r'(?m)^PASS '+re.escape(top)+r'\b',log): raise RuntimeError(f'No PASS marker: {name}')
        if top=='tb_isa20_trace' and not re.search(r'mask=fffff\s+result=20\b',log,re.I): raise RuntimeError('Incomplete trace coverage or wrong result')
        if top=='tb_isa20_interactive_cpu' and not re.search(r'coverage=fffff\b',log,re.I): raise RuntimeError('Incomplete CPU coverage')
    print('ALL ISA20 TESTS PASSED');print(f'Logs and VCD: {out}')

if __name__=='__main__': main()
