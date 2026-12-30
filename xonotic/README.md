# Xonotic

Planned flagship game for quartz. [Xonotic uses DarkPlaces](https://xonotic.org/faq/). The desktop renderer requires OpenGL 3.2. Quartz currently exposes fixed-function rendering and a programmable subset.

## Try the Linux host provider

From the directory containing the quartz and recipes checkouts, with the
preview runner built and the local release data packaged, run

```sh
recipes/xonotic/run-linux.sh
```

The launcher uses `quartz/target/Xonotic.gem` and creates a private Chert
volume at `quartz/target/xonotic-profile.img`. Optional arguments select
the gem and profile paths in that order. Keep the profile on the same
filesystem as the build directory for initial creation. The runner holds
an exclusive volume lock. The port relies on that lock for its dedicated
`saves/` directory. A launch without a profile uses read-only mode.

The experimental Linux provider needs a hardware EGL driver with a 4.5
core context for bounded readback. The engine selects its GL32 path.
The launcher grants display, input and sound, without network access.
Some menu images are missing. A working match has yet to be verified.

```sh
QUARTZ_SHADER_TEST=provider recipes/xonotic/check-shader.sh
QUARTZ_HOST_GL=1 recipes/xonotic/check-startup.sh quartz/target/Xonotic.gem
```

The first command resolves every required name from the pinned source,
links 13 real shader pairs and checks textured and indexed draws. The
second runs the packaged game for up to 40 seconds and checks the menu
program and pixel variation at frame 60. Neither test establishes full
OpenGL conformance. Leave both variables unset for the original fallback
tests. The rendering details below describe that fallback.

## Release checks

- Record the engine revision and matching data release. Verify the input files and retain source, attribution and license records.
- Build the client against the quartz SDK. Check required graphics calls against both providers before extending the shared interface.
- Launch the same gem on Linux and native quartz. Test a bot match, map changes, pointer capture, audio, multiplayer and clean shutdown.
- Restart with the same profile and verify settings. Repeat with a fresh profile and verify that the gem digest stays unchanged.
- Verify standalone installation, repository updates and detached operation.

## Local client build

The [client recipe](recipe.mica) builds the engine and its source record. The local assembly step adds the seven original Xonotic 0.8.6 PK3 files, licensing documents and a checksum list. The checksums identify the local inputs used for testing. They do not authenticate an upstream release. Keep this experimental build local.

From the Quartz OS checkout, with the SDK, recipe cache and preview runner prepared, choose unused output paths.

```sh
target/debug/proof recipe build ../recipes/xonotic target/recipe-cache target/client.gem --ports ../ports
../recipes/xonotic/pack-local.sh target/client.gem /path/to/Xonotic target/Xonotic.gem
../recipes/xonotic/check-startup.sh target/Xonotic.gem
```

The startup regression requires KVM and a graphical session with VirGL. It checks that Linux and native Quartz execute the same configuration scripts from the read-only mounted data. It currently expects the engine to stop at the OpenGL version check. Replace this expectation when that check passes. No playable game frame has been demonstrated. Linux gets a fresh private profile and the native test uses a sector-padded snapshot with no saves volume. Neither test grants audio or network access.

## Headless engine check

The [Mica recipe](../darkplaces/recipe.mica) builds DarkPlaces from the pinned upstream archive at revision `d93f9c4292039354a2b8d40d11bc386891e55fe5`. Apply changes through the sibling `ports/darkplaces` series. The package contains the engine, source, patches, SDK and lock. It has no game data.

From the workspace root, run this separately from other VM checks.

```sh
recipes/check --darkplaces
```

The check fetches the pinned archive, builds the gem in isolation and rebuilds it from its exported sources. It uses the Linux host to stage the gem and a tiny startup script on a temporary Chert volume. Both hosts then launch the packed gem with a read-only view of the game directory. The script waits for frames before quitting. Missing start map and menu messages are expected. The test checks startup, script execution, frame progression and shutdown. Keep this diagnostic out of the game release repository.

To keep the file, run from the quartzOS checkout after building the proof tool.

```sh
target/debug/proof recipe fetch ../recipes/darkplaces target/recipe-cache --ports ../ports
target/debug/proof recipe build ../recipes/darkplaces target/recipe-cache target/darkplaces.gem --ports ../ports
```

Run `recipes/xonotic/probe.sh` to test keyboard, pointer and focus handling with synthetic events against the upstream headers. Run `recipes/xonotic/check-thread.sh` for the thread adapter test.

## Remaining platform work

- The desktop GL path requires OpenGL 3.2. Validate physical input, display presentation and the engine’s own shader programs and render targets.
- Exercise the 48 kHz stereo adapter with a running client. The mixer submits 480 frames per period.
- Verify private audio and image codecs. The PK3 reader now uses streaming raw DEFLATE. Loading arbitrary host libraries, installing POSIX signal handlers and polling host stdin are disabled.
- Verify profile writes. Append and advisory lock requests currently fail. Exercise the client with a private writable profile and verify save, relaunch and rollback.

### Checking the graphics port

Run `quartz/tests/pixels.sh` after the demo build, then run `recipes/xonotic/check-gl.sh`.
The second command lists missing names from the engine's core lookup table and
exits with status 1 while gaps remain. An exported name says nothing about
supported arguments or GL conformance.

All 201 core names bind. The tests cover a single std140 vertex block
containing one mat4, BC1–BC3 blocks, 3D slice copies and level-zero color
attachments. Volume uploads do not implement sampler3D. Occlusion counters
work on software targets, including offscreen targets in GPU sessions.
Accelerated screen draws still need device counters. Multisample storage
accepts zero samples only. Keep the reported GL version at the actual subset.

The shader tests cover shared uniforms across stages, active variable
reflection, matrix transforms and integer vector conversion. Integer values
must survive readback exactly before conversion to floating point. Other
checks copy framebuffer pixels while a pack buffer is bound and verify
separate alpha blending with reverse subtraction.

The pixel test runs one gem on Linux and native Quartz with acceleration on
and off. It checks shader compilation and linking, vertex arrays, indexed
draws, mapped buffers and interpolation. At the sample point a red varying
is about 0.25. Squaring it in the fragment stage should produce 16/255.
Squaring it at the vertices would produce about 64/255.

The second pass samples a 32 × 16 texture drawn by the first pass. Tests check
depth rejection, stencil readback, attachment resizing and deletion, texture
orientation, UV offsets and interpolated tint. The two stages deliberately
declare their varyings in different orders.

Quartz has 16 vertex attribute slots. The reader supports normalized or raw
integer data, floats and doubles. The GLSL subset accepts up to three
varyings. Two independent vec2 texture coordinates share a vec4 interpolator.
The other interpolator carries color. The sampler uniforms choose the texture
units, so declaration order and binding order can differ. There are 32
binding slots and two simultaneous samples. Cube textures support six
independent face uploads, mip generation and readback. Cube sampling
is still missing. Shader and program storage grows on demand. The test
holds 36 linked programs and checks deferred deletion.

Quartz compiles nested arithmetic into a short list of instructions. Each
stage has room for eight immutable locals and twelve temporary results.
Expressions support parentheses, unary minus, component-wise arithmetic,
min, max, abs, clamp and mix. The compiler also supports square matrix
transforms and dot products of two vec3 or two vec4 values.

For a varying `v`, computing `v*v` before interpolation gives the wrong
answer. Quartz sends up to three arithmetic instructions and two inputs
to the pixel backend for work that must happen after interpolation.
Software, Linux GL and VirGL consume the same instructions. Expressions
that exceed these limits fail compilation.

Texture operations still use specific patterns. Two sampler2D fetches
can multiply or add. The second texture can also blend with the first
using its own alpha. RGB modulation and uniform alpha scaling are supported.

One final `if` can select between arithmetic assignments. The predicate
can be a boolean uniform, its negation, or a float uniform compared with
a numeric literal. Supply an `else` or set the output before the branch.
Quartz chooses the branch once per draw. A final
`if (color.a < 0.5) discard;` runs per fragment through the alpha test.
The cutoff must be a constant between zero and one. Combining this with
a second nontrivial fixed-function alpha test is unsupported.

Vertex expressions run on the CPU. Accelerated screen draws use VirGL or
Linux GL for interpolation and sampling. Offscreen draws use the shared
software rasterizer and upload dirty color data on target changes.

Offscreen framebuffers support two same-size level-zero color textures.
A shader may write two direct vec4 outputs. Bind output names before
linking to override declaration order. The draw buffer list routes the
resulting locations to attachments. Blending and color masks apply to both.
Depth may come from a renderbuffer or a level-zero texture. Disable color reads
and writes for a depth-only texture pass. Depth tests and readback use float
storage. GPU sampling currently converts depth to an 8-bit red channel.
Stencil storage is available through renderbuffers.

Separate read and draw bindings
support the capture path. Color blits accept in-bounds sources, nearest or
linear filtering, flipped rectangles and a scissored destination. The CPU
snapshots the source and scales into a software target. Blits to the GPU
screen and depth or stencil copies are unsupported. Pixel pack buffers
accept BGRA readback at a byte offset and reject mapped or undersized storage.

Run `recipes/xonotic/check-shader.sh` with the local DarkPlaces checkout.
The host unwraps the C header. For each of 13 variants the pixel gem
passes four strings to `glShaderSource` — the GLSL 140 version directive,
the GLSL140 define, stage and feature defines, and the complete upstream
shader text. Quartz handles conditional compilation and expands object
and single-argument macros within bounded storage.

The MODE_GENERIC tests use USEDIFFUSE and
USEVIEWTINT, including separate USEALPHAKILL and USEREFLECTCUBE variants.
Three USESPECULAR variants exercise USECOLORMAPPING, USEGLOW and
USEVERTEXTEXTUREBLEND with the two texture units bound in reverse order.
A separate pixel test changes only the second coordinate to verify that
the two samples are independent.

The depth variant covers MODE_DEPTH_OR_SHADOW without skeletal
animation or RGB depth encoding. Another checks basic MODE_POSTPROCESS
against an unmodulated texture sample, without tint, bloom or antialiasing.
Two further variants test view tint and bloom separately. Tint mixes the
sample with a uniform color using that color's alpha. Bloom packs two UV
pairs into one vec4, subtracts a bias from the second sample, clamps the
difference and adds it to the first. The test switches rows in the second
texture while keeping the first coordinate fixed. Combined bloom and tint,
saturation, gamma ramps and FXAA remain unsupported.

Three more variants run the complete base MODE_FLATCOLOR, MODE_VERTEXCOLOR
and MODE_LIGHTMAP stage bodies. The compiler recognizes a sampled color
with separate RGB and alpha factors. The vertex stage transforms the UVs
and packs the second coordinate pair for lightmaps. A lightmapped draw
uses QG1 words 11–13 for the diffuse scale. Clear commands still use those
words for clear values. The test changes the scale between draws.

The tests compare synthetic pixels on Linux and native quartz with GPU
commands enabled and disabled. They cover selected permutations only.
General helper functions, skeletal animation and water shaders still need
work. Passing these tests does not establish OpenGL 3.2 compatibility.

Separate probes extract the upstream diffuse, halfway-vector specular
and desktop shadow macros. Specular lighting uses scalar `pow`. With a
dot product of 0.6 and an exponent of 2, the expected intensity is 0.36.
A fragment can also compare an interpolated component to a constant using
`<` or `>=` and select between two opaque constant colors. This works
because one unused alpha lane carries the signed distance to the threshold.

For shadow lookup, multiply a vec4 by `texture(shadow, coord)`. Use a
sampler2DShadow, a vec3 containing UV and reference depth, and a depth
texture with comparison enabled and LEQUAL. Set both filters to nearest
or both to linear. Linear filtering compares four neighboring depths
before blending their visibility. Accelerated draws currently sample an
eight-bit red channel. Software uses the stored floating-point depth.
Near a shadow edge they can disagree.

The full ShadowMapCompare function, combined normal and specular maps,
general control flow, three or four color outputs and the remaining material
permutations are still open. Keep the client's 3.2 check intact.
