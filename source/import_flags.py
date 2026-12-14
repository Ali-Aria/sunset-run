from pathlib import Path
assets=Path(__file__).resolve().parents[1]/'game'/'assets'
for p in assets.rglob('*.import'):
    orig=p.read_text('utf-8')
    s=orig
    if 'importer="texture"' in s and '.svg' not in p.name:
        s=s.replace('mipmaps/generate=false','mipmaps/generate=true').replace('detect_3d/compress_to=1','detect_3d/compress_to=0')
        if p.suffixes[-2] in ['.jpg','.jpeg'] or 'env' in p.parts and '.png' in p.name:
            s=s.replace('compress/mode=0','compress/mode=2').replace('compress/high_quality=false','compress/high_quality=true')
            if 'nor_gl' in p.name:s=s.replace('compress/normal_map=0','compress/normal_map=1')
    if 'vela.glb' in p.name:s=s.replace('meshes/generate_lods=true','meshes/generate_lods=false').replace('meshes/force_disable_compression=false','meshes/force_disable_compression=true').replace('meshes/create_shadow_meshes=true','meshes/create_shadow_meshes=false')
    if s!=orig:p.write_text(s,'utf-8')
