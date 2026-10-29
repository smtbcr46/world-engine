"""Independent standard-library structural checks, not Khronos Validator."""
import json,struct,sys
from pathlib import Path
work,out=map(Path,sys.argv[1:3]); reports=[]
for name in ['contemporary-residence','traditional-townhouse']:
    raw=(work/'public/assets/models'/f'{name}.glb').read_bytes()
    magic,version,length=struct.unpack_from('<III',raw); assert magic==0x46546c67 and version==2 and length==len(raw)
    size,kind=struct.unpack_from('<II',raw,12); assert kind==0x4e4f534a
    g=json.loads(raw[20:20+size]); bin_size,bin_kind=struct.unpack_from('<II',raw,20+size)
    assert bin_kind==0x004e4942 and bin_size>0 and 28+size+bin_size==len(raw)
    assert all('uri' not in b and b['byteLength']<=bin_size for b in g['buffers'])
    assert g['images'] and all('uri' not in i and 'bufferView' in i for i in g['images'])
    assert all(v.get('byteOffset',0)+v['byteLength']<=g['buffers'][v['buffer']]['byteLength'] for v in g['bufferViews'])
    assert any('normalTexture' in m for m in g['materials'])
    assert any('metallicRoughnessTexture' in m.get('pbrMetallicRoughness',{}) for m in g['materials'])
    def triangles(node):
        n=g['nodes'][node]; total=0
        if 'mesh' in n:
            for p in g['meshes'][n['mesh']]['primitives']:
                assert p.get('mode',4)==4
                assert all(a in p['attributes'] for a in ['POSITION','NORMAL','TANGENT','TEXCOORD_0'])
                a=g['accessors'][p['indices'] if 'indices' in p else p['attributes']['POSITION']]
                assert a['count']%3==0; total+=a['count']//3
        return total+sum(triangles(c) for c in n.get('children',[]))
    counts=[triangles(next(i for i,n in enumerate(g['nodes']) if n.get('name')==f'LOD{level}')) for level in range(3)]
    metadata=json.loads((work/'asset-source/architecture250'/f'{name}.json').read_text())
    assert counts==[l['triangles'] for l in metadata['lods']]
    assert counts[0]>counts[1]>counts[2]
    reports.append({'id':name,'passed':True,'embeddedImages':len(g['images']),'lodTriangles':counts,'method':'Independent Python structural checks; NOT Khronos'})
(out/'glb.json').write_text(json.dumps({'passed':True,'khronos':'not run','assets':reports},indent=2))
