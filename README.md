# caos-apple

Build rules and runners for Apple platforms, macOS and iOS, in caos: Swift
apps compiled on Linux workers, with Apple's SDKs imported from a Mac, and
(planned) runners on a Mac that install, launch and test what was built.

## Contents

- [`demos/hello-swiftui-mac`](demos/hello-swiftui-mac/README.md): a SwiftUI
  macOS app, cross-compiled on Linux and run on a Mac. The working proof of
  the toolchain, SDK and linker setup, and the starting point for reusable
  rules.

## Apple's SDKs

Apple's SDKs may not be redistributed, so none is ever committed here. Build
rules pin an SDK by its caos hash, which resolves only on a caos server it was
imported into. Each demo's README says how to import one.

## Related tools in caos

`caos-std/sendme-import` and `caos-std/sendme-export` move files between caos and
another machine over iroh: an SDK in from a Mac, a built app back out.
