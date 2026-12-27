# HD2 BF3 Kill Feedback v0.3.0: Bundler & patch_0 packer for 8-module architecture.
# Preserves all 16 ribbon materials/textures + native 512x256 RGBA8 blue_glow GPU texture (35 entries total).
import struct
import subprocess
import sys
import zipfile
from pathlib import Path
from PIL import Image

REPO = Path(r'C:\Users\mczyc\.gemini\antigravity\scratch\hd2-bf3-killfeed')
SRC = REPO / 'src'
PY = Path(r'C:\Users\mczyc\AppData\Local\Python\pythoncore-3.12-64\python.exe')
TOOLS = Path(r'C:\Users\mczyc\.gemini\antigravity\scratch\hd2-skills\hd2-gameplay-mod\tools')
SRKIT = Path(r'C:\Users\mczyc\.gemini\antigravity\scratch\hd2-skills\hd2-hud-dev\vendor\hd2-srkit')
SCRATCH = Path(r'C:\Users\mczyc\.gemini\antigravity\brain\b5f76b3c-ba89-41ba-92a0-824abb2dfaef\scratch')

BF4_ZIP = Path(r'C:\Users\mczyc\.gemini\antigravity\scratch\hd2-bf4-killfeed\dist\BF4_Kill_Feedback_v1.2.2.zip')
GLOW_PNG = REPO / 'reference' / 'blue_glow.png'
BUNDLE_OUT = SCRATCH / 'main_v030_bundled.lua'
DIST_ZIP = REPO / 'dist' / 'BF3_Kill_Feedback_v0.3.0.zip'

TYPE_LUA = 0xA14E8DFA2CD117E2
TYPE_TEX = 0xCD4238C6A0C69E32
TYPE_MAT = 0xEAC0B497876ADEDF

RIBBONS = [
    'anti_tank', 'assault_rifle', 'demolition', 'dmr',
    'eagle', 'energy', 'exosuit', 'handgun',
    'mbt', 'mcom', 'melee', 'orbital',
    'pdw', 'sentry', 'shotgun', 'support_weapon',
]

SUBMODULES = [
    ('mods/local/bf3_killfeed/core/state', SRC / 'core' / 'state.lua'),
    ('mods/local/bf3_killfeed/data/catalog', SRC / 'data' / 'catalog.lua'),
    ('mods/local/bf3_killfeed/audio/sfx_bank', SRC / 'audio' / 'sfx_bank.lua'),
    ('mods/local/bf3_killfeed/sim/telemetry', SRC / 'sim' / 'telemetry.lua'),
    ('mods/local/bf3_killfeed/sim/attribution', SRC / 'sim' / 'attribution.lua'),
    ('mods/local/bf3_killfeed/ui/renderer', SRC / 'ui' / 'renderer.lua'),
    ('mods/local/bf3_killfeed/ui/options', SRC / 'ui' / 'options.lua'),
]

MAIN_LUA = SRC / 'main.lua'


def run_tool(script_name: str, target: Path) -> None:
    cmd = [str(PY), str(TOOLS / script_name), str(target)]
    res = subprocess.run(cmd, capture_output=True, text=True, encoding='utf-8', errors='replace')
    if res.returncode != 0:
        print(f'[FAIL] {script_name} on {target}:\n{res.stdout}\n{res.stderr}')
        raise SystemExit(1)
    out = res.stdout.strip()
    print(f'[ OK ] {script_name} {target.name}: {out.splitlines()[-1] if out else "ok"}')


def build_bundle() -> bytes:
    parts = [
        '-- HD2-Addon: mods/local/bf3_killfeed\n',
        '-- BF3 Kill Feedback v0.3.0 (bundled from modular 8-file src/)\n',
        'local _preload = package.preload\n',
    ]
    for mod_name, path in SUBMODULES:
        if not path.is_file():
            raise FileNotFoundError(f'Missing submodule: {path}')
        code = path.read_text(encoding='utf-8')
        parts.append(f'_preload["{mod_name}"] = function(...)\n')
        parts.append(code)
        if not code.endswith('\n'):
            parts.append('\n')
        parts.append('end\n')

    main_code = MAIN_LUA.read_text(encoding='utf-8')
    main_lines = main_code.splitlines(keepends=True)
    if main_lines and main_lines[0].startswith('-- HD2-Addon:'):
        main_code = ''.join(main_lines[1:])
    parts.append(main_code)
    bundle = ''.join(parts)
    BUNDLE_OUT.write_text(bundle, encoding='utf-8')
    data = bundle.encode('utf-8')
    print(f'[ OK ] Bundled {len(SUBMODULES) + 1} modules -> {BUNDLE_OUT} ({len(data):,} bytes)')
    return data


def build_rgba8_mipchain(png_path: Path) -> bytes:
    img = Image.open(png_path).convert('RGBA')
    w, h = img.size
    assert (w, h) == (512, 256), f'Expected 512x256, got {w}x{h}'
    chunks = []
    cur = img
    cw, ch = w, h
    while True:
        chunks.append(cur.tobytes())
        if cw == 1 and ch == 1:
            break
        nw, nh = max(1, cw // 2), max(1, ch // 2)
        cur = cur.resize((nw, nh), Image.Resampling.LANCZOS)
        cw, ch = nw, nh
    data = b''.join(chunks)
    assert len(data) == 699052, f'Unexpected mipchain size: {len(data)}'
    return data


def pack_and_zip(lua_bytes: bytes) -> None:
    sys.path.insert(0, str(SRKIT))
    from srkit.container.package import Package, TocEntry
    from srkit.util import murmur64_hash

    with zipfile.ZipFile(BF4_ZIP, 'r') as zf:
        toc_in = zf.read('core/9ba626afa44a3aa3.patch_0')
        gpu_in = zf.read('core/9ba626afa44a3aa3.patch_0.gpu_resources')
        str_in = zf.read('core/9ba626afa44a3aa3.patch_0.stream')

    pkg = Package.parse(toc_in, gpu_data=gpu_in, stream_data=str_in, load_blobs=True)
    assert len(pkg.entries) == 33, f'Expected 33 entries in base core patch_0, got {len(pkg.entries)}'

    old_mat_map = {murmur64_hash(f'mods/local/bf4_killfeed/img/{r}'): r for r in RIBBONS}
    tex_by_id = {e.file_id: e for e in pkg.entries if e.type_id == TYPE_TEX}
    assert len(tex_by_id) == 16, f'Expected 16 textures, got {len(tex_by_id)}'

    tpl_tex = next(iter(tex_by_id.values()))
    tpl_tex_toc = bytes(tpl_tex.toc_data)
    tpl_mat = next(e for e in pkg.entries if e.type_id == TYPE_MAT)
    tpl_mat_toc = bytearray(tpl_mat.toc_data)
    tpl_mat_old_tid = next(tid for tid in tex_by_id if struct.pack('<Q', tid) in tpl_mat_toc)

    lua_entries = [e for e in pkg.entries if e.type_id == TYPE_LUA]
    assert len(lua_entries) == 1
    le = lua_entries[0]
    new_lua_id = murmur64_hash('mods/local/bf3_killfeed')
    le.file_id = new_lua_id
    le.set_data(toc=struct.pack('<II', len(lua_bytes), 2) + lua_bytes)

    expected_mat_tex = {}
    remapped_tex = set()
    for e in pkg.entries:
        if e.type_id != TYPE_MAT:
            continue
        rid = old_mat_map.get(e.file_id)
        if not rid:
            raise KeyError(f'Unknown material file_id {hex(e.file_id)}')
        new_mat_id = murmur64_hash(f'mods/local/bf3_killfeed/img/{rid}')
        new_tex_id = murmur64_hash(f'mods/local/bf3_killfeed/img/{rid}_tex')
        mtoc = bytearray(e.toc_data)
        found_tids = [tid for tid in tex_by_id if struct.pack('<Q', tid) in mtoc]
        assert len(found_tids) == 1
        old_tex_id = found_tids[0]
        mtoc = mtoc.replace(struct.pack('<Q', old_tex_id), struct.pack('<Q', new_tex_id), 1)
        e.file_id = new_mat_id
        e.set_data(toc=bytes(mtoc))
        te = tex_by_id[old_tex_id]
        assert old_tex_id not in remapped_tex
        remapped_tex.add(old_tex_id)
        te.file_id = new_tex_id
        expected_mat_tex[new_mat_id] = (rid, new_tex_id)

    assert len(expected_mat_tex) == 16 and len(remapped_tex) == 16

    glow_gpu = build_rgba8_mipchain(GLOW_PNG)
    glow_mat_id = murmur64_hash('mods/local/bf3_killfeed/img/blue_glow')
    glow_tex_id = murmur64_hash('mods/local/bf3_killfeed/img/blue_glow_tex')
    glow_mat_toc = bytes(tpl_mat_toc.replace(struct.pack('<Q', tpl_mat_old_tid), struct.pack('<Q', glow_tex_id), 1))

    glow_tex_entry = TocEntry(
        type_id=TYPE_TEX, file_id=glow_tex_id,
        unknown1=tpl_tex.unknown1, unknown2=tpl_tex.unknown2,
        unknown3=tpl_tex.unknown3, unknown4=tpl_tex.unknown4,
    )
    glow_tex_entry.set_data(toc=tpl_tex_toc, gpu=glow_gpu, stream=b'')
    pkg.add_entry(glow_tex_entry)

    glow_mat_entry = TocEntry(
        type_id=TYPE_MAT, file_id=glow_mat_id,
        unknown1=tpl_mat.unknown1, unknown2=tpl_mat.unknown2,
        unknown3=tpl_mat.unknown3, unknown4=tpl_mat.unknown4,
    )
    glow_mat_entry.set_data(toc=glow_mat_toc, gpu=b'', stream=b'')
    pkg.add_entry(glow_mat_entry)
    expected_mat_tex[glow_mat_id] = ('blue_glow', glow_tex_id)

    out_toc, out_gpu, out_str = pkg.to_bytes()

    # Round-trip verify
    vpkg = Package.parse(out_toc, gpu_data=out_gpu, stream_data=out_str, load_blobs=True)
    assert len(vpkg.entries) == 35, f'Round-trip entry count mismatch: {len(vpkg.entries)}'
    vlua = [e for e in vpkg.entries if e.type_id == TYPE_LUA]
    assert len(vlua) == 1 and vlua[0].file_id == new_lua_id
    v_len, v_ver = struct.unpack('<II', vlua[0].toc_data[:8])
    assert v_ver == 2 and v_len == len(lua_bytes)
    assert vlua[0].toc_data[8:] == lua_bytes, 'Round-trip Lua bytes mismatch'
    vtex_ids = {e.file_id for e in vpkg.entries if e.type_id == TYPE_TEX}
    vmats = [e for e in vpkg.entries if e.type_id == TYPE_MAT]
    assert len(vtex_ids) == 17 and len(vmats) == 17
    for m in vmats:
        rid, exp_tid = expected_mat_tex[m.file_id]
        assert exp_tid in vtex_ids and struct.pack('<Q', exp_tid) in m.toc_data

    DIST_ZIP.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(DIST_ZIP, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=6) as oz:
        for top in ('manifest.json', 'LICENSE', 'README.md', 'CHANGELOG.md'):
            p = REPO / top
            if p.is_file():
                oz.write(p, top)
        oz.writestr('core/9ba626afa44a3aa3.patch_0', out_toc)
        oz.writestr('core/9ba626afa44a3aa3.patch_0.gpu_resources', out_gpu)
        oz.writestr('core/9ba626afa44a3aa3.patch_0.stream', out_str)
        for opt_dir in ('hide_hitmarker', 'hide_killstreak'):
            src_dir = REPO / 'patches' / opt_dir
            for f in sorted(src_dir.iterdir()):
                if f.is_file():
                    oz.write(f, f'{opt_dir}/{f.name}')

    print(f'[ OK ] PACKAGED & VERIFIED: {DIST_ZIP} ({DIST_ZIP.stat().st_size:,} bytes)')
    print(f'       core patch_0: toc={len(out_toc):,}, gpu={len(out_gpu):,}, stream={len(out_str):,}, entries=35')


def main() -> None:
    skip_zip = '--no-zip' in sys.argv
    for _, path in SUBMODULES:
        run_tool('lint_lua.py', path)
        run_tool('count_locals.py', path)
    run_tool('lint_lua.py', MAIN_LUA)
    run_tool('count_locals.py', MAIN_LUA)

    lua_bytes = build_bundle()
    run_tool('lint_lua.py', BUNDLE_OUT)
    if not skip_zip:
        pack_and_zip(lua_bytes)


if __name__ == '__main__':
    main()
