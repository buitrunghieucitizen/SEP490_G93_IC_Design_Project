#!/usr/bin/env python3
"""Run exact enabled Gowin Verilog source list and old/new regression suites."""
import argparse, pathlib, shutil, subprocess, sys, re
HERE=pathlib.Path(__file__).resolve().parent

def enabled_rtl(project):
    # Gowin project may have a non-standard XML declaration. Read only the
    # FileList, using the same strict format as the reviewed installer.
    project_text=(project/'Project_Capstone.gprj').read_text(encoding='utf-8-sig')
    sections=re.findall(r'<FileList>\s*(.*?)\s*</FileList>',project_text,re.S)
    if len(sections)!=1:
        raise ValueError('Expected exactly one Gowin FileList')
    entry=re.compile(r'<File\s+path="([^"<>]+)"\s+type="([^"<>]+)"\s+enable="([01])"\s*/>')
    entries=entry.findall(sections[0])
    if not entries or entry.sub('',sections[0]).strip():
        raise ValueError('Unexpected Gowin FileList format')
    rtl=[]
    seen=set()
    for path,kind,enabled in entries:
        if kind!='file.verilog' or enabled!='1':
            continue
        source=(project/path).resolve()
        if not source.is_relative_to(project.resolve()) or not source.is_file():
            raise ValueError('Missing or invalid enabled Verilog file: '+path)
        if source in seen:
            raise ValueError('Duplicate enabled Verilog file: '+path)
        seen.add(source)
        rtl.append(str(source))
    if not rtl:
        raise ValueError('No enabled Verilog files in Gowin FileList')
    print('PASS: Gowin FileList verified without XML parser; enabled RTL files:',len(rtl),flush=True)
    return rtl

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('root',type=pathlib.Path);p.add_argument('--iverilog',default='iverilog');p.add_argument('--vvp',default='vvp');p.add_argument('--real-uart',action='store_true');a=p.parse_args()
    for cmd in [a.iverilog,a.vvp]:
        if not shutil.which(cmd) and not pathlib.Path(cmd).is_file():sys.exit('Missing simulator: '+cmd)
    root=a.root.resolve();project=root/'Project_Capstone';tb=root/'Code'/'tb';out=project/'out'/'xtea_lite';out.mkdir(parents=True,exist_ok=True)
    try: rtl=enabled_rtl(project)
    except (ValueError,OSError) as e: sys.exit('STOP: '+str(e))
    jobs=[('tb_isa20_interactive_parser',rtl+[str(tb/'tb_isa20_interactive_parser.v')],[],'PASS tb_isa20_interactive_parser'),
          ('tb_isa20_interactive_cpu',rtl+[str(tb/'tb_isa20_interactive_cpu.v')],[],'coverage=fffff'),
          ('tb_isa20_interactive_uart',rtl+[str(tb/'tb_isa20_interactive_uart.v')],[],'PASS tb_isa20_interactive_uart:'),
          ('tb_xtea_lite',rtl+[str(HERE/'tb_xtea_lite.v')],[],'PASS XTEA Lite parser/engine/formatter integration')]
    if a.real_uart: jobs.append(('tb_isa20_interactive_uart',rtl+[str(tb/'tb_isa20_interactive_uart.v')],['-P','tb_isa20_interactive_uart.REAL_UART=1'],'PASS tb_isa20_interactive_uart:'))
    def run(cmd,log):
        print('>',subprocess.list2cmdline(cmd),flush=True)
        with log.open('w',encoding='utf-8') as f:
            proc=subprocess.Popen(cmd,cwd=project,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,errors='replace')
            for line in proc.stdout:print(line,end='',flush=True);f.write(line)
            code=proc.wait()
        if code:raise RuntimeError(f'Exit {code}: {log}')
        return log.read_text(encoding='utf-8')
    for top,files,params,marker in jobs:
        name=top+('_real' if params else '');exe=out/(name+'.vvp')
        run([a.iverilog,'-g2012','-Wall','-I',str(tb),'-s',top,'-o',str(exe)]+params+files,out/(name+'.compile.log'))
        log=run([a.vvp,str(exe)],out/(name+'.log'))
        if marker not in log:raise RuntimeError(f'No PASS marker: {name}')
    print('ALL REPO REGRESSIONS PASSED; logs:',out)
if __name__=='__main__':main()
