# Xonotic

[Xonotic](https://xonotic.org/faq/) runs on the DarkPlaces engine. The experimental Linux port uses the host OpenGL driver. Native Quartz still uses a limited graphics provider.

## Try the Linux host provider

From the directory containing the quartz and recipes checkouts, with the
preview runner built and the local release data packaged, run

```sh
recipes/xonotic/run-linux.sh --match
```

This starts Stormkeep with two bots and a disposable profile. Allow time for the map to load. Use WASD to move, the mouse to aim and left click to fire. Exit with the game menu. Omit `--match` for the normal menu and persistent saves. The window starts at the primary monitor's resolution. The Linux OpenGL provider follows the actual window size, including changes made by the window manager. Resize the window to change the rendering resolution or press Alt+Enter to toggle fullscreen. To request a smaller starting window, set `QUARTZ_SIZE=1280x720`. The supported range is 320×200 through 8192×8192, subject to GPU limits.

The regular launcher uses `quartz/target/Xonotic.gem` and creates a private Chert
volume at `quartz/target/xonotic-profile.img`. Optional arguments select
the gem and profile paths in that order. The runner holds
an exclusive volume lock. The port relies on that lock for its dedicated
`saves/` directory. A launch without a profile uses read-only mode.

The Linux provider presents directly to the X11 window through EGL when
available. Set `QUARTZ_GL_COPY=1` to diagnose driver problems using the
older image-copy path. Both use the same display dimensions.

The experimental Linux provider needs a hardware EGL driver with a 4.5
core context for bounded readback. The engine selects its GL32 path.
The default launcher grants display, input and sound. Network access requires `--online` or `--connect`.
The game requests a 1536 MiB heap ceiling, committed on demand, and a 120-second loading deadline per frame. These overrides apply only to this launch. Linux testing reached live combat on Stormkeep. The host startup test requests a looping track, checks engine playback state and reads the saved player name after a clean quit. It does not measure speaker output.

```sh
QUARTZ_SHADER_TEST=provider recipes/xonotic/check-shader.sh
QUARTZ_HOST_GL=1 recipes/xonotic/check-startup.sh quartz/target/Xonotic.gem
```

The first command resolves every required name from the pinned source,
links 13 real shader pairs and checks textured and indexed draws. The
second allows 105 seconds for a menu session and checks the menu
program, pixel variation at frame 60, music state and persistence after quit.
Neither test establishes full
OpenGL conformance. Leave both variables unset for the original fallback
tests. The rendering details below describe that fallback.

## Browse public servers on Linux

From the workspace root, run

```sh
recipes/xonotic/run-linux.sh --online
```

Open Multiplayer, select a server running a bundled map and join. The launcher
uses Python 3 to resolve the upstream master names and request IPv4 and IPv6 directories.
It grants access to the responding masters and listed public endpoints on
ports 1024 and above. This shares your public IP with queried servers. DarkPlaces
refreshes its own list and pings through the grant. Restart to include newly
listed addresses. The directory is unauthenticated and changes between launches.

Online and direct sessions share `quartz/target/xonotic-multiplayer.img`.
Quit normally to save your player name, preferences and key bindings.
The launcher reserves `data/autoexec/quartz.cfg` for session commands and
`data/quartz-maps.txt` for map requests.
Your own `data/autoexec.cfg` runs afterward. A profile can only be open once.
Use guest servers. This build lacks the d0_blind_id library for signed identities. Stats uploads and identity registration are outside the UDP grant.

### Download missing maps automatically

Pass a local text catalog of trusted maps. Each line contains a SHA-256 digest
and the exact HTTP or HTTPS URL announced by the server. Get the digest from
a trusted publisher. A server can trigger a download only for a listed URL.

```sh
printf '%s %s\n' "$sha256" "$url" > maps.txt
recipes/xonotic/run-linux.sh --online --maps maps.txt
recipes/xonotic/run-linux.sh --connect '[::1]:26000' --maps maps.txt
```

When a server requests a missing pack the game looks up its exact URL and
asks for the corresponding digest. The launcher checks its own catalog,
downloads the pack and checks its digest and ZIP contents. The client mounts
it on the same connection and attempts to save a copy in the profile.
The game can pause during a transfer. The helper has a 30 second deadline
and a 64 MiB limit per pack. Up to four distinct requests are cached per
launch, including failures. Redirects are disabled. Without a catalog,
automatic HTTP downloads stay off.

The catalog accepts up to 512 distinct filenames. Use public URLs without
credentials. The client can read the URL list. Files remain in the profile
between sessions. To test with a synthetic pack, set `QUARTZ_TEST_MAP=1`
when running `check-multiplayer.sh` below. This exercises a stock server's
pack request and plays Stormkeep on an isolated loopback network.

### Add a map before connecting

Supply the map URL and a SHA-256 digest obtained from a trusted publisher.

```sh
recipes/xonotic/run-linux.sh --online --map "$url" "$sha256"
recipes/xonotic/run-linux.sh --connect '[::1]:26000' --map "$url" "$sha256"
```

The `--map` option fetches one PK3 immediately. Both modes cap each PK3 at 64 MiB.
It checks the digest and ZIP contents before writing `data/<filename>.pk3`
in the profile. Reusing a filename replaces that map. Subsequent launches
can omit `--map`. Only install trusted maps.

## Join a server on Linux

Pass the numeric IPv4 or bracketed IPv6 address and port of a trusted Xonotic server. For a
server listening on the same machine on port 26000, run

```sh
recipes/xonotic/run-linux.sh --connect 127.0.0.1:26000
recipes/xonotic/run-linux.sh --connect '[::1]:26000'
```

This grants UDP to that address and port
for this session. Quit and relaunch to change servers. This mode skips discovery.
The Linux broker supports datagrams
up to 4096 bytes. The browser uses six bytes per IPv4 packet and 22 per IPv6 packet for addressing.

Run `recipes/xonotic/check-multiplayer.sh /path/to/Xonotic` to start a stock
dedicated server and the gem in an isolated network namespace. Supply the
release directory containing `xonotic-linux64-dedicated` and `data/`.
Set `QUARTZ_TEST_PEER='[::1]:26392'` to test IPv6. The test needs user namespaces, iproute2 and a graphical session.
Run `python3 recipes/xonotic/check-network.py` to check mixed master responses, map integrity and rejected redirects with a local HTTP fixture.

## Measuring a match

From the workspace root, run the game with timing enabled, then quit normally.

```sh
QUARTZ_FRAME_STATS=1 recipes/xonotic/run-linux.sh --match >match.log 2>&1
python3 recipes/xonotic/frames.py <match.log
```

For an automatic run use `recipes/xonotic/run-linux.sh --benchmark >match.log 2>&1`.
It uses a fresh disposable profile, sets both frame caps to 120 and schedules
a quit 75 seconds after the map command. Loading consumes some of the timer.
The report skips the first 60 presents. For a combat sample, join the game
and filter the log with `sed -n '/is now playing/,$p' match.log | python3 recipes/xonotic/frames.py`.
Keep resolution, map, focus and game state the same when comparing runs.
QFRAME measures time between GPU helper presents and counts command packets.
QINPUT measures the first event delivered by the broker until the next
presentation. It excludes device latency, events waiting in the desktop
queue and monitor scanout. Timings include any overhead from logging.

## Release checks

- Record the engine revision and matching data release. Verify the input files and retain source, attribution and license records.
- Build the client against the quartz SDK. Check required graphics calls against both providers before extending the shared interface.
- Launch the same gem on Linux and native quartz. Test a bot match, map changes, pointer capture, audio, multiplayer and clean shutdown.
- Restart with the same profile and verify settings. Repeat with a fresh profile and verify that the gem digest stays unchanged.
- Verify standalone installation, repository updates and detached operation.

## Local client build

The [client recipe](recipe.mica) builds the engine and its source record. The recipe selects the optional JPEG decoder with `(codec jpeg)`. Local assembly needs Python 3 and FFmpeg with Vorbis decoding. It creates a separate PK3 containing PCM copies of effects and 22.05 kHz music and preserves the original packs. This takes extra space and can take several minutes. The local assembly step adds the seven original Xonotic 0.8.6 PK3 files, licensing documents and a checksum list. The checksums identify the local inputs used for testing. They do not authenticate an upstream release. Keep this experimental build local.

From the Quartz OS checkout, with the SDK, recipe cache and preview runner prepared, choose unused output paths.

```sh
target/debug/proof recipe build ../recipes/xonotic target/recipe-cache target/client.gem --ports ../ports
../recipes/xonotic/pack-local.sh target/client.gem /path/to/Xonotic target/Xonotic.gem
../recipes/xonotic/check-startup.sh target/Xonotic.gem
```

The startup regression requires KVM and a graphical session with VirGL. It checks that Linux and native Quartz execute the same configuration scripts from the read-only mounted data. It currently expects the engine to stop at the OpenGL version check. Replace this expectation when that check passes. That fallback test is separate from the Linux host GL match. Linux gets a fresh private profile and the native test uses a sector-padded snapshot with no saves volume. Neither test grants audio or network access.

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

## Check map changes on Linux

Run `recipes/xonotic/run-linux.sh --soak >soak.log 2>&1` with a disposable
profile. The game starts two bots on Stormkeep, switches to Fuse and quits.
Check both maps, the engine's music state and config save with
`grep -E 'SpawnServer:|Currently looping|Saving config' soak.log`.
Playback status alone cannot confirm audible output.

## Signed previews

Use the preview 7 CLI with the trusted release key. Set `QUARTZ_CLI` to the absolute path of a staged `lib/gem` when testing a new build. With the signing key available to GnuPG, run `recipes/xonotic/release.sh sign Xonotic.gem 2 NEW_DIRECTORY`. Increment the serial for each release. The first public preview uses serial 1.

The script signs a streaming inventory, verifies the staged files against the installed key and emits `Xonotic.gem` with `Xonotic.inventory.gpg`. Publish the two together under the Linux preview URL. Keep that URL stable across upgrades. A mismatched pair fails verification.

Run `recipes/xonotic/release.sh install /absolute/release/directory` or pass an HTTPS mirror. Use `sync` in place of `install` for upgrades. Run `recipes/xonotic/check-release.sh /path/to/original/Xonotic.gem` to exercise the update workflow and verify the original preview with its bundled inventory.
