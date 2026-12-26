"""يبني ويرندر لقطات المؤثرات البصرية للحلقة ٤ («أقساط أبو فهد») بـ EffectCraft Headless CLI.
ينتج مشروع tools/ep4_vfx.ecproj و٣ ملفات VFX بدقة 1080×1920 @ 30fps في public/vfx/:
  - e4_sting_vfx.mp4   : هالة ذهبية + إضاءة شعاعية لختم «حكاية بيت»
  - e4_impact_vfx.mp4  : موجة تصادم قسطين (أحمر وذهبي) مع Glow و Radial Light Burst
  - e4_zado_vfx.mp4    : هالة زادو المعتمد (#7AE3B6 / #A6F5D9 / #1B734E) لدخوله
"""
import json, os, shutil, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
VFX_DIR = os.path.join(ROOT, 'public', 'vfx')
PROJ = os.path.join(HERE, 'ep4_vfx.ecproj')
EC = shutil.which('effectcraft-cli') or '/home/antigravity/.local/bin/effectcraft-cli'

os.makedirs(VFX_DIR, exist_ok=True)

def step(cmd, params=None):
    return {'command': cmd, 'params': params or {}}

def anim_keys(layer, path, keyframes):
    out = [step('prop.toggleAnimation', {'layer': layer, 'path': path, 'value': True})]
    for t, val in keyframes:
        out.append(step('prop.addKey', {'layer': layer, 'path': path, 'time': t, 'value': val}))
    out.append(step('keys.select', {'keys': [{'layer': layer, 'path': path, 'time': t} for t, _ in keyframes]}))
    out.append(step('keys.easyEase', {'which': 'both'}))
    return out

commands = []

# ── 1) Composition: E4_Sting (2.4s) ───────────────────────────────────────────
commands += [
    step('comp.new', {'name': 'E4_Sting', 'width': 1080, 'height': 1920, 'frameRate': 30, 'duration': 2.4, 'background': '#050814', 'open': True}),
    # Outer golden geometric ring
    step('layer.newShape', {'kind': 'ellipse', 'name': 'GoldRingOuter', 'size': [680, 680], 'fill': '#000000', 'fillOpacity': 0, 'stroke': '#e9a940', 'strokeWidth': 6, 'position': [540, 960]}),
    step('effect.apply', {'effect': 'ec.stylize.glow', 'layers': ['GoldRingOuter']}),
    *anim_keys('GoldRingOuter', 'transform/scale', [(0.0, [35, 35]), (0.55, [104, 104]), (2.35, [118, 118])]),
    *anim_keys('GoldRingOuter', 'transform/opacity', [(0.0, 0), (0.35, 92), (1.9, 85), (2.35, 0)]),
    # Inner rotating polygon frame
    step('layer.newShape', {'kind': 'polygon', 'name': 'GeoFrame', 'size': [520, 520], 'fill': '#000000', 'fillOpacity': 0, 'stroke': '#f6dc9b', 'strokeWidth': 4, 'position': [540, 960]}),
    step('effect.apply', {'effect': 'ec.stylize.glow', 'layers': ['GeoFrame']}),
    step('effect.apply', {'effect': 'ec.generate.cclightsweep', 'layers': ['GeoFrame']}),
    *anim_keys('GeoFrame', 'transform/scale', [(0.05, [20, 20]), (0.6, [100, 100]), (2.35, [110, 110])]),
    *anim_keys('GeoFrame', 'transform/rotation', [(0.0, -28), (2.35, 22)]),
    *anim_keys('GeoFrame', 'transform/opacity', [(0.05, 0), (0.4, 88), (1.95, 78), (2.35, 0)]),
    # Horizontal golden light bar
    step('layer.newShape', {'kind': 'rect', 'name': 'SweepBar', 'size': [760, 8], 'fill': '#f8e0a4', 'fillOpacity': 95, 'strokeOpacity': 0, 'position': [540, 960]}),
    step('effect.apply', {'effect': 'ec.stylize.glow', 'layers': ['SweepBar']}),
    step('effect.apply', {'effect': 'ec.generate.cclightburst', 'layers': ['SweepBar']}),
    *anim_keys('SweepBar', 'transform/scale', [(0.1, [0, 100]), (0.55, [100, 100]), (1.9, [105, 70]), (2.35, [0, 40])]),
    *anim_keys('SweepBar', 'transform/opacity', [(0.1, 0), (0.35, 100), (1.9, 90), (2.35, 0)]),
]

# ── 2) Composition: E4_Impact (2.2s) — Two installments colliding on Day 27 ──
commands += [
    step('comp.new', {'name': 'E4_Impact', 'width': 1080, 'height': 1920, 'frameRate': 30, 'duration': 2.2, 'background': '#000000', 'open': True}),
    # Left installment card/orb (Car installment) slams from left to center
    step('layer.newShape', {'kind': 'rounded', 'name': 'LeftStrike', 'size': [360, 210], 'fill': '#c9241f', 'fillOpacity': 24, 'stroke': '#ff5a52', 'strokeWidth': 7, 'position': [-260, 820]}),
    step('effect.apply', {'effect': 'ec.stylize.glow', 'layers': ['LeftStrike']}),
    *anim_keys('LeftStrike', 'transform/position', [(0.0, [-260, 820]), (0.42, [340, 880]), (0.52, [310, 880]), (2.1, [300, 880])]),
    *anim_keys('LeftStrike', 'transform/rotation', [(0.0, -14), (0.42, -3), (2.1, -2)]),
    *anim_keys('LeftStrike', 'transform/opacity', [(0.0, 0), (0.15, 95), (1.75, 85), (2.15, 0)]),
    # Right installment card/orb (AC installment) slams from right to center
    step('layer.newShape', {'kind': 'rounded', 'name': 'RightStrike', 'size': [360, 210], 'fill': '#e9a940', 'fillOpacity': 24, 'stroke': '#ffd37a', 'strokeWidth': 7, 'position': [1340, 960]}),
    step('effect.apply', {'effect': 'ec.stylize.glow', 'layers': ['RightStrike']}),
    *anim_keys('RightStrike', 'transform/position', [(0.0, [1340, 960]), (0.42, [740, 900]), (0.52, [770, 900]), (2.1, [780, 900])]),
    *anim_keys('RightStrike', 'transform/rotation', [(0.0, 14), (0.42, 3), (2.1, 2)]),
    *anim_keys('RightStrike', 'transform/opacity', [(0.0, 0), (0.15, 95), (1.75, 85), (2.15, 0)]),
    # Central shockwave ring expanding on collision at t=0.42s
    step('layer.newShape', {'kind': 'ellipse', 'name': 'ShockRing1', 'size': [240, 240], 'fill': '#000000', 'fillOpacity': 0, 'stroke': '#ff5a52', 'strokeWidth': 14, 'position': [540, 890]}),
    step('effect.apply', {'effect': 'ec.stylize.glow', 'layers': ['ShockRing1']}),
    step('effect.apply', {'effect': 'ec.generate.cclightburst', 'layers': ['ShockRing1']}),
    *anim_keys('ShockRing1', 'transform/scale', [(0.38, [15, 15]), (0.45, [90, 90]), (1.3, [420, 420])]),
    *anim_keys('ShockRing1', 'transform/opacity', [(0.38, 0), (0.43, 100), (1.25, 0)]),
    # Secondary golden shockwave
    step('layer.newShape', {'kind': 'ellipse', 'name': 'ShockRing2', 'size': [220, 220], 'fill': '#000000', 'fillOpacity': 0, 'stroke': '#f6dc9b', 'strokeWidth': 8, 'position': [540, 890]}),
    step('effect.apply', {'effect': 'ec.stylize.glow', 'layers': ['ShockRing2']}),
    *anim_keys('ShockRing2', 'transform/scale', [(0.44, [15, 15]), (1.55, [360, 360])]),
    *anim_keys('ShockRing2', 'transform/opacity', [(0.44, 0), (0.52, 92), (1.5, 0)]),
]

# ── 3) Composition: E4_ZadoAura (3.2s) — Official Zado Sheet Mint/Emerald Palette
commands += [
    step('comp.new', {'name': 'E4_ZadoAura', 'width': 1080, 'height': 1920, 'frameRate': 30, 'duration': 3.2, 'background': '#000000', 'open': True}),
    # Mint orbital ring (#7AE3B6) matching ZADO Character Sheet
    step('layer.newShape', {'kind': 'ellipse', 'name': 'ZadoHaloOuter', 'size': [760, 260], 'fill': '#000000', 'fillOpacity': 0, 'stroke': '#7ae3b6', 'strokeWidth': 10, 'position': [540, 1020]}),
    step('effect.apply', {'effect': 'ec.stylize.glow', 'layers': ['ZadoHaloOuter']}),
    *anim_keys('ZadoHaloOuter', 'transform/scale', [(0.0, [25, 25]), (0.5, [104, 104]), (3.1, [118, 118])]),
    *anim_keys('ZadoHaloOuter', 'transform/rotation', [(0.0, -12), (1.6, 5), (3.1, -6)]),
    *anim_keys('ZadoHaloOuter', 'transform/opacity', [(0.0, 0), (0.35, 92), (2.7, 82), (3.15, 0)]),
    # Highlight Cyan inner orbital ring (#A6F5D9)
    step('layer.newShape', {'kind': 'ellipse', 'name': 'ZadoHaloInner', 'size': [580, 200], 'fill': '#000000', 'fillOpacity': 0, 'stroke': '#a6f5d9', 'strokeWidth': 6, 'position': [540, 1010]}),
    step('effect.apply', {'effect': 'ec.stylize.glow', 'layers': ['ZadoHaloInner']}),
    step('effect.apply', {'effect': 'ec.generate.cclightsweep', 'layers': ['ZadoHaloInner']}),
    *anim_keys('ZadoHaloInner', 'transform/scale', [(0.1, [20, 20]), (0.6, [100, 100]), (3.1, [112, 112])]),
    *anim_keys('ZadoHaloInner', 'transform/rotation', [(0.0, 10), (1.6, -7), (3.1, 8)]),
    *anim_keys('ZadoHaloInner', 'transform/opacity', [(0.1, 0), (0.45, 95), (2.75, 80), (3.15, 0)]),
    # Soft Emerald Core Pulse (#1B734E)
    step('layer.newShape', {'kind': 'ellipse', 'name': 'ZadoCore', 'size': [460, 460], 'fill': '#1b734e', 'fillOpacity': 36, 'stroke': '#7ae3b6', 'strokeWidth': 4, 'position': [540, 960]}),
    step('effect.apply', {'effect': 'ec.stylize.glow', 'layers': ['ZadoCore']}),
    step('effect.apply', {'effect': 'ec.generate.cclightrays', 'layers': ['ZadoCore']}),
    *anim_keys('ZadoCore', 'transform/scale', [(0.0, [15, 15]), (0.55, [105, 105]), (1.8, [96, 96]), (3.1, [108, 108])]),
    *anim_keys('ZadoCore', 'transform/opacity', [(0.0, 0), (0.35, 85), (2.7, 72), (3.15, 0)]),
]

cmd_file = os.path.join(HERE, 'ep4_vfx_commands.json')
with open(cmd_file, 'w', encoding='utf-8') as f:
    json.dump(commands, f, indent=1)

env = os.environ.copy()
env['EFFECTCRAFT_CPU_INFLIGHT'] = '2'

print('Building EffectCraft project:', PROJ, flush=True)
subprocess.run([EC, '--empty', '--save-as', PROJ, 'run', '--commands', cmd_file], check=True, env=env)

for comp, name, preview_t in [
    ('E4_Sting', 'e4_sting_vfx', 0.8),
    ('E4_Impact', 'e4_impact_vfx', 0.55),
    ('E4_ZadoAura', 'e4_zado_vfx', 0.9),
]:
    out_mp4 = os.path.join(VFX_DIR, f'{name}.mp4')
    out_png = os.path.join(VFX_DIR, f'{name}_check.png')
    print(f'Rendering {comp} -> {out_mp4}', flush=True)
    subprocess.run([EC, 'render', '--project', PROJ, '--comp', comp, '--out', out_mp4, '--format', 'h264', '--fps', '30', '--audio', 'off'], check=True, env=env)
    subprocess.run([EC, 'render-frame', '--project', PROJ, '--comp', comp, '--time', str(preview_t), '--out', out_png], check=True, env=env)

os.remove(cmd_file)
print('EffectCraft VFX plates complete!', flush=True)
