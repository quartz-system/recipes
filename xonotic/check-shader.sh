#!/usr/bin/env bash
# Send the desktop engine source and permutation defines to the gem.
set -euo pipefail
root=$(cd "$(dirname "$0")/../../quartz" && pwd)
src=${1:-$root/target/darkplaces-src}
header=$(mktemp)
trap 'rm -f "$header"' EXIT
python3 - "$src/shader_glsl.h" >"$header" <<'PY'
import json, subprocess, sys, pathlib, re
source=pathlib.Path(sys.argv[1]).with_name("vid_shared.c").read_text()
names=sorted(set(re.findall(r'\{"core", "(gl\w+)"',source)))
assert names
print('static const char *const dp_core[] = {'+','.join(map(json.dumps,names))+'};')
text = open(sys.argv[1]).read().splitlines()
# Extract the desktop diffuse and shadow macros for focused pixel probes.
defs = [json.JSONDecoder().raw_decode(line)[0] for line in text if line.startswith('"#')]
macros = ''.join(line for line in defs if line.startswith((
    '#define sat(', '#define possat(', '#define possatdot(', '# define cast_myhalf float',
    '# define SHADEDIFFUSE myhalf diffuse = cast_myhalf(float(possatdot(',
    '#  define SHADESPECULAR(specpow) myhalf3 specularnormal = normalize(lightnormal + eyenormal);myhalf specular = pow(cast_myhalf(float(possatdot(surfacenormal, specularnormal))), 1.0 + specpow);\n',
    '# define dp_shadow2D(a,b) float(texture(')))
for key, snippet in [('SPEC_BODY','SHADESPECULAR(gloss)'), ('DIFFUSE_BODY','SHADEDIFFUSE'), ('SHADOW_CALL','dp_shadow2D(shadow,v)')]:
    code = subprocess.check_output(['cpp','-P','-undef','-nostdinc','-Dmyhalf=float','-Dmyhalf3=vec3','-'],
        input=macros+snippet+'\n', text=True)
    print('#define '+key, json.dumps(code))
# Process the C header exactly once, leaving the embedded GLSL directives intact.
lines = subprocess.check_output(['cpp','-P','-undef','-nostdinc',sys.argv[1]],text=True)
shader = ''.join(json.JSONDecoder(strict=False).raw_decode(line.lstrip())[0]
                 for line in lines.splitlines() if line.lstrip().startswith('"'))
print('static const char dp_source[] = '+json.dumps(shader)+';')
for key, flags in {
    'LIGHTMAP':'MODE_LIGHTMAP', 'FLAT':'MODE_FLATCOLOR', 'VERTEXCOLOR':'MODE_VERTEXCOLOR',
    'DP':'', 'ALPHA':'USEALPHAKILL', 'RGB':'USEREFLECTCUBE',
    'MOD':'USESPECULAR USECOLORMAPPING', 'GLOW':'USESPECULAR USEGLOW',
    'MIX':'USESPECULAR USEVERTEXTEXTUREBLEND', 'POST':'MODE_POSTPROCESS',
    'TINT':'MODE_POSTPROCESS USEVIEWTINT', 'BLOOM':'MODE_POSTPROCESS USEBLOOM',
    'DEPTH':'MODE_DEPTH_OR_SHADOW',
}.items():
    if not flags.startswith('MODE_'):
        flags = 'MODE_GENERIC USEDIFFUSE USEVIEWTINT '+flags
    for stage in ('VERTEX','FRAGMENT'):
        defines = [stage+'_SHADER',*flags.split()]
        print('#define '+key+'_'+stage, json.dumps(''.join('#define '+x+'\n' for x in defines)))
PY
case ${QUARTZ_SHADER_TEST:-pixels} in
    pixels|provider) QUARTZ_SHADER_HEADER="$header" "$root/tests/${QUARTZ_SHADER_TEST:-pixels}.sh" ;;
    *) exit 2 ;;
esac
