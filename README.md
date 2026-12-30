# Quartz recipes

The first two recipes build the document reader and join utility from the sibling Quartz checkout. Both use the same isolated Rust builder. The combine example builds a Cargo binary with a separate streams library and the Quartz SDK. The check script packs its sources before building. Remote inputs use reviewed SHA-256 digests and a separate fetch step. The qcat example starts from a plain Cargo release and uses a two-patch series in the sibling ports checkout. The make and cmake examples compile the same two C files. The check compares their executable bytes and runs both on Linux and native Quartz. Run `./check --darkplaces` for the [headless DarkPlaces engine check](xonotic/README.md). The graphical Xonotic client is still a porting experiment.

```lisp
(recipe "document"
  (version "0.1")
  (source "document.rs")
  (build rust))
```

Run `./check` on a Linux development machine with the Quartz, framework, Depth and ports repositories beside this one. Run `cargo fetch --locked` in Quartz once to cache the host tool dependencies. It builds each gem, unpacks and rebuilds it, then compares the Linux output with the native VM output. Run it separately from other VM tests.

The sample locks record the local compiler profile. If the profile differs, prepare a fresh lock in a scratch directory and review the difference. See the [Quartz recipe guide](../quartz/docs/reference/recipes.md) in the local workspace.


## Build tools and release checks

The default C examples require GCC, GNU Make and CMake. Use QUARTZ_CMAKE to select a native CMake executable. The test script also recognizes a local CMake installation in quartz/target/cmake-host/cmake/data. Cache the C runtime dependencies with `cargo fetch --locked --manifest-path ../quartz/userspace/c/Cargo.toml` from this checkout.

Run `./check --upstream` separately to build inih r58 with Meson and libcsv 3.0.3 with Autotools. These are upstream test programs packaged as gems. This check requires the sibling ports checkout, system Python 3.11 or newer, Meson, Ninja and standard GNU build utilities. These tools run only on the build host. For a private Meson install, set `QUARTZ_MESON` to the absolute directory containing mesonbuild. The script also detects `../quartz/target/meson-host`. The first run downloads pinned archives into `../quartz/target/recipe-cache`. Later runs can reuse the verified cache. Each test runs on Linux and native Quartz after a byte-for-byte rebuild.

Run `./check-updates` from cron or CI for a quiet report of newer stable tags. Add `--audit` to download and verify pinned remote sources. No local fixtures track a remote release. For the full report run `../quartz/target/debug/proof recipe updates .`.
