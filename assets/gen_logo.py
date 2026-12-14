n,k=12,4; SW=2*n+2; SH=n+k; c0=n
UP,DN,TX,BG,KEY,LBL="#b58900","#e45a57","#268bd2","#002b36","#dc5d9b","#839496"
items=[("f","Find file"),("r","Recent files"),("g","Grep text"),
       ("s","Restore session"),("e","File explorer"),("c","Edit config"),
       ("d","IDE doctor"),("u","Plugins"),("q","Quit")]
W=58; OFF=(W-SW)//2; H=SH+1+3+2
g=[[None]*W for _ in range(H)]
def put(r,c,ch,col,b=False,force=False):
    if g[r][c+OFF] is None or force: g[r][c+OFF]=(ch,col,b)
for r in range(n):
    put(r,c0-r,'/',UP,True); put(r,c0+1+r,'\\',UP,True)
for R in range(k,SH):
    i=SH-1-R
    put(R,c0-i,'\\',DN); put(R,c0+1+i,'/',DN)
for c in range(1,SW-1): put(k-1,c,'_',DN)
for c in range(2,SW-2): put(n-1,c,'_',UP,True)
# Set VERSION (with the leading v); it is centred automatically. VER matches the start screen.
# Texts overwrite grid cells and never move the lines; like the start screen, a text that
# does not fit with one blank on each side is left out.
VERSION,VER="v1.3.2","#2aa198"
for row,s,col,b in((7,"Neovim",TX,True),(8,"Longhand",TX,True),(9,VERSION,VER,False)):
    start=c0-(len(s)-1)//2
    if any(g[row][c+OFF] is not None for c in range(start-1,start+len(s)+1)): continue
    for j,ch in enumerate(s):
        if ch!=' ': put(row,start+j,ch,col,b,True)
for idx,(key,label) in enumerate(items):
    r=SH+1+idx//3; c=(idx%3)*20
    g[r][c]=(key,KEY,False)
    for j,ch in enumerate(label):
        if ch!=' ': g[r][c+3+j]=(ch,LBL,False)
# The line under the menu, as the start screen shows it, measured on this machine:
# nvim (your Longhand) is started three times with a UI, in a pseudo-terminal, and
# the middle start-up time is kept. LOGO_STATS="..." sets the line by hand instead.
def measure(runs=3):
    import json,os,pty,select,signal,struct,fcntl,termios,tempfile,time
    out=os.path.join(tempfile.mkdtemp(),"stats.json")
    probe=("autocmd UIEnter * ++once lua vim.defer_fn(function() local s=require('lazy').stats() "
           "local v=vim.version() vim.fn.writefile({vim.json.encode({v=v.major..'.'..v.minor..'.'..v.patch,"
           f"n=s.count,ms=s.startuptime}})}},'{out}') vim.cmd('qa!') end,200)")
    got=[]
    for _ in range(runs):
        pid,fd=pty.fork()
        if pid==0:
            fcntl.ioctl(0,termios.TIOCSWINSZ,struct.pack("HHHH",40,120,0,0))
            os.chdir(os.path.dirname(out))
            try: os.execvp("nvim",["nvim","-i","NONE","--cmd",probe])
            finally: os._exit(127)
        end=time.time()+60
        while time.time()<end:
            if select.select([fd],[],[],0.5)[0]:
                try:
                    if not os.read(fd,65536): break
                except OSError: break
            elif os.waitpid(pid,os.WNOHANG)[0]: break
        else: os.kill(pid,signal.SIGKILL)
        try: os.waitpid(pid,0)
        except ChildProcessError: pass
        os.close(fd)
        if os.path.exists(out):
            got.append(json.load(open(out))); os.remove(out)
    os.rmdir(os.path.dirname(out))
    if not got: raise SystemExit("gen_logo: could not start nvim to measure it; set LOGO_STATS")
    ms=sorted(r["ms"] for r in got)[len(got)//2]
    r=got[-1]
    return f"Neovim {r['v']} · {r['n']} plugins · started in {int(ms+0.5)} ms"
import os
stats=os.environ.get("LOGO_STATS") or measure()
print("gen_logo:", stats, file=__import__("sys").stderr)
st=(W-len(stats))//2
for j,ch in enumerate(stats):
    if ch!=' ': g[H-1][st+j]=(ch,"#657b83",False)
for row in g: print(''.join(x[0] if x else ' ' for x in row))
cw,chh,fs,pad=12,24,20,40
w=W*cw+2*pad; h=H*chh+2*pad
o=[f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}" role="img" aria-label="Longhand start screen: ASCII hexagram and key menu">',
   '<title>Longhand</title>',
   f'<rect width="{w}" height="{h}" rx="12" fill="{BG}"/>',
   f'<g font-family="ui-monospace,SFMono-Regular,Menlo,Consolas,\'DejaVu Sans Mono\',\'Liberation Mono\',monospace" font-size="{fs}" text-anchor="middle">']
for r,row in enumerate(g):
    for c,x in enumerate(row):
        if x:
            ch,col,b=x
            ch={'<':'&lt;','&':'&amp;'}.get(ch,ch)
            bold=' font-weight="bold"' if b else ''
            o.append(f'<text x="{pad+c*cw+cw/2:g}" y="{pad+r*chh+18}" fill="{col}"{bold}>{ch}</text>')
o+=['</g>','</svg>']
open('logo.svg','w').write('\n'.join(o)+'\n')
