# caos-apple

Build rules and runners for Apple platforms, macOS and iOS, in caos. Swift
apps are compiled on Linux workers against Apple SDKs imported from a Mac.
Runners on a Mac, which will install, launch and test what was built, are
planned.

## Using a rule from another repository

Name the rule by locator, pinned to a commit of this repository, and pass
your sources. For example, as the `.caos-expr` of a directory in your
repository:

```text
run --base:@@=github:softmax-universe/caos-apple?rev=<sha>&dir=rules/mac-app --src:@=Sources/MyApp --name=MyApp
```

Evaluating that directory builds the app. A locator descends through this
repository's evaluated root, so the rule arrives with its image and SDK in
place, and your repository needs nothing else of this one. Each rule's README
lists its arguments.

The SDKs resolve only on a caos server they were imported into
([`sdks/`](sdks/README.md)).

## Contents

| path | |
|---|---|
| [`rules/mac-app`](rules/mac-app/README.md) | Build one macOS app bundle from a directory of Swift sources. |
| [`images/swift`](images/swift/flake.nix) | The image the rules run on: the swift.org Swift 6.1.2 Linux toolchain, with upstream lld as its Mach-O linker. A script worker. |
| [`sdks/`](sdks/README.md) | Apple's SDKs, by caos hash only, and how to import one. |
| [`demos/hello-swiftui-mac`](demos/hello-swiftui-mac/README.md) | A SwiftUI app built with `rules/mac-app`, and how to get it onto a Mac. |

## How the repository is put together

The root [`.caos-expr`](.caos-expr) works as caos' own does. It mounts caos'
core (the flake-builder among it) at `caos-core/`, from a pinned caos rev, and
runs caos' `deep-deps` over the tree. Any directory can then name what it
depends on in a `DEPS` file, by path, and find it at `DEEP-DEPS/<name>`.
`rules/mac-app` names `images/swift` and `sdks/macosx-15.5` that way.

The root [`flake.lock`](flake.lock) is the one nixpkgs pin for every image
here: `images/*` take it from `DEPS`, and caos' flake-builder places it.
Move it with `caos-std/flake-update` on this directory.

## Related tools in caos

`caos-std/sendme-import` and `caos-std/sendme-export` move files between
caos and another machine over iroh: an SDK in from a Mac, a built app back
out.
