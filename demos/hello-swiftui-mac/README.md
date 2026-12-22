# hello-swiftui-mac

A SwiftUI app for macOS, built on Linux in caos and run on a Mac. It is the
proof that the pieces fit: the swift.org Linux toolchain, Apple's SDK and a
Mach-O linker, with no Xcode and no Mac in the build.

```text
run(path="<this directory>")   ->  tree: build.log, HelloSwiftUI.app
```

This directory is a caos tool: run it from the path where it sits in your
session (for example `sources/caos-apple/<layer>/demos/hello-swiftui-mac`).
It takes no arguments and builds every directory under `apps/`, one app per
directory of `.swift` files. A build takes about 75 seconds, or about four
minutes when `image/` has changed.

## Getting the app onto a Mac

With caos' `sendme-export` (caos `std/sendme-export`, reached as
`caos-std/sendme-export`), given the result tree's hash:

```text
run(path="caos-std/sendme-export", arguments={"object": "<result tree hash>", "name": "build"})
```

It returns a `sendme receive <ticket>` command at once and keeps serving for
10 minutes. A tree is sent as `build.tar`, because sendme does not carry file
modes and the app's executable would lose its x bit. On the Mac:

```bash
nix run github:NixOS/nixpkgs/dc5d91f840324650bac8c379428c7037a416959a#sendme -- receive <ticket>
```

```bash
tar xf build.tar && open build/HelloSwiftUI.app
```

The `nixpkgs` rev gives sendme 0.36.0, the version caos' own lock gives the
tools today; both tools print theirs, and the two ends must agree.

The binary is ad-hoc signed by the linker, which is enough to run it on your
own Mac. Files written by sendme are not quarantined, so Gatekeeper does not
step in.

## How the build works

`build.sh` runs in `image/`, a Nix flake built by caos' flake-builder:

- **Toolchain.** The official swift.org Swift 6.1.2 for Ubuntu 24.04, patched
  with autoPatchelfHook to run on Nix's glibc. It must match the Swift that
  built the SDK (Xcode's Apple Swift 6.1.2 here), or the compiler cannot read
  the SDK's `.swiftinterface` files for SwiftUI and AppKit.
- **Linker.** nixpkgs' upstream LLVM `lld`, as the toolchain's `ld64.lld`. The
  toolchain's own lld refuses Darwin ("This version of lld does not support
  linking for platform macOS"). It is named in the toolchain's bin/ rather
  than passed as `-ld-path`, so clang still knows the linker is lld and passes
  `-platform_version` and `-arch`.
- **Resource dir.** The Linux toolchain's `lib/swift` carries Linux builds of
  system modules (`dispatch`, `os`, `Block`, `CoreFoundation`, ...) whose
  module maps clash with the SDK's ("redefinition of module 'Dispatch'").
  `build.sh` makes a resource dir of symlinks without them.
- **SDK.** One `.tar.xz` blob, unpacked in the worker. Fetching the unpacked
  SDK from caos file by file (tens of thousands of files) exhausts the
  worker's ports.
- **Bundle.** `build.sh` writes `Contents/MacOS/<App>`, `Info.plist` and
  `PkgInfo` itself.

## The SDK

The SDK is Apple's and may not be redistributed, so it is never committed;
`.caos-expr` pins it by its caos hash. That hash resolves only on the caos
server it was imported into. To use another SDK, or another server:

1. On a Mac, pack the SDK:

   ```bash
   SDK=$(realpath "$(xcrun --sdk macosx --show-sdk-path)"); tar -C "$(dirname "$SDK")" --options xz:threads=0 -cJf ~/MacOSX.sdk.tar.xz "$(basename "$SDK")"
   ```

2. Send it: `nix run github:NixOS/nixpkgs/dc5d91f840324650bac8c379428c7037a416959a#sendme -- send ~/MacOSX.sdk.tar.xz`.
3. In caos, run `caos-std/sendme-import` with the ticket, and put the blob
   hash it returns in `.caos-expr` as `--sdk:hash=`.
4. If its Swift differs (`xcrun swift --version`), change the toolchain
   version in `image/flake.nix` to match.

## Known rough edges

- `image/` belongs to this demo, because a caos expression cannot name a
  path outside its own directory. Sharing one toolchain image between demos
  and iOS rules needs DEPS/deep-deps in this repository.
- `image/flake.lock` is a copy of caos' root lock (a superset; nix prunes the
  inputs this flake does not declare).
- The linker warns `directory not found for option -L.../macosx`: harmless.
- Only arm64 macOS 15 is targeted.
