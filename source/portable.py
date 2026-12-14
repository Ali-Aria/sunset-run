"""Package a local, offline Windows copy of the released game. No network calls."""
import hashlib,zipfile
from pathlib import Path
root=Path(__file__).resolve().parents[1]
archive=root/'dist'/'Sunset-Run-v1.1.0-Windows-x64.zip'
archive.parent.mkdir(exist_ok=True)
contents=['dist/Sunset Run.exe','开始驾驶.txt','LICENSE','source/美术和声音来源.txt','source/Godot-LICENSE.txt','source/Godot-thirdparty.txt']
def digest(f):
    h=hashlib.sha256()
    while chunk:=f.read(4*1024*1024): h.update(chunk)
    return h.hexdigest()
with zipfile.ZipFile(archive,'w',zipfile.ZIP_DEFLATED,compresslevel=4) as z:
    for name in contents:
        z.write(root/name,'Sunset Run/'+Path(name).name)
with zipfile.ZipFile(archive,'r') as z:
    assert z.testzip() is None
    for name in contents:
        with (root/name).open('rb') as src, z.open('Sunset Run/'+Path(name).name) as dest:
            signature=digest(src)
            assert signature==digest(dest)
            print('MATCH',name,signature)
    print('Verified',len(z.namelist()),'entries,',archive.stat().st_size,'bytes')
with archive.open('rb') as arc:
    print('ZIP SHA256',digest(arc))
