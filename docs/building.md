# Building cmux

The shortest path from a checkout to a runnable Debug app. For contribution
setup, checks and the pull request flow see [CONTRIBUTING.md](../CONTRIBUTING.md);
for tagged-build internals see
[tagged builds](../skills/cmux-dev-workflow/references/tagged-builds.md).

## Prerequisites

- macOS 14 or newer.
- Xcode with the command-line tools selected. The pinned toolchain is Xcode 26.
- The Metal compiler. On Xcode 26 it is a separate download:
  `xcodebuild -downloadComponent MetalToolchain`.
- Zig for Ghostty's CLI helper. `brew install zig` can install a newer release
  than Ghostty accepts; check `zig version`. Ghostty currently needs **0.16.x**.
  If your default is another version, install 0.16 and point the build at it:
  `CMUX_ZIG=/path/to/zig-0.16.0` and prepend that directory to `PATH`.
- Rust (`rustup`/`cargo`) for the bundled cmux-cua. Go is optional for the Cloud
  tunnel extension; a Debug build without it uses a stub engine.

## One-time setup

```bash
git clone --recursive https://github.com/manaflow-ai/cmux.git
cd cmux
./scripts/setup.sh
```

`setup.sh` initializes submodules, checks the toolchains above, and downloads the
checksum-pinned `GhosttyKit.xcframework` for the exact ghostty submodule commit.
If the download fails it can build Ghostty from source (slow); force that with
`CMUX_GHOSTTYKIT_NO_PREBUILT=1`.

For an existing checkout, the two steps that matter are:

```bash
git submodule update --init --recursive
./scripts/ensure-ghosttykit.sh
```

`ensure-ghosttykit.sh` needs `ghostty/include/ghostty.h`, so initialize the
submodule first.

## Build a tagged app

Tagged builds isolate the app name, bundle id, debug socket and DerivedData, so
they do not collide with a running cmux or with another agent's build:

```bash
CMUX_DEV_BACKEND_MODE=local ./scripts/reload.sh --tag my-feature
```

- `--build-only` compiles a temporary bundle for validation and removes it; the
  app is not left behind.
- `--launch` builds and opens the app. It requires a development credentials file
  (`~/.secrets/cmuxterm-dev.env`, created by `scripts/setup-team-dev.sh`). Without
  it, open the built app directly (see below).
- `--no-global-cli-links` keeps the tagged build from changing your global
  `cmux` CLI links.
- `CMUX_DEV_BACKEND_MODE=local` selects the local backend origin for checkouts
  that are not the maintainers' shared development checkout.

Rebuilds with the same tag reuse that tag's DerivedData; a new tag starts cold.

## Where the app is

`reload.sh` prints an `App path:` line when it succeeds. It is normally:

```text
~/Library/Developer/Xcode/DerivedData/cmux-<tag>/Build/Products/Debug/cmux DEV <tag>.app
```

The tag is lowercased and characters other than letters and digits become `-`
(`Fix/ABC-1` becomes `fix-abc-1`). Open the app with:

```bash
open "$HOME/Library/Developer/Xcode/DerivedData/cmux-<tag>/Build/Products/Debug/cmux DEV <tag>.app"
```

The tagged CLI and socket sit beside it:

```bash
CMUX_TAG=<tag> scripts/cmux-debug-cli.sh list-workspaces

# socket
/tmp/cmux-debug-<tag>.sock
```

The CLI binary is at
`<app>/Contents/Resources/bin/cmux`. Do not use the untagged `cmux DEV.app`, the
global `/tmp/cmux-cli` for a tagged app, or the user's installed
`/Applications/cmux.app` for testing.

## Checks before building or pushing

```bash
python3 scripts/verify-local.py
```

Runs the fast static checks that apply to the diff (Swift syntax, localization,
project and test wiring, schema parity). It does not compile the app, so also do
a `--build-only` build when native code changed.

For app-host test compilation:

```bash
./scripts/test-unit.sh \
  -derivedDataPath "$HOME/Library/Developer/Xcode/DerivedData/cmux-<tag>-tests" \
  build-for-testing
```

That compiles the test target; it does not execute tests. Focused test runs go
through CI with `scripts/run-e2e.sh`; see
[local vs CI validation](../skills/cmux-testing/references/local-vs-ci-validation.md).

## Troubleshooting

- **`zig 0.16.0 is required to build the Ghostty CLI helper`**: the default zig
  is a different version. Install 0.16.x and run the build with
  `CMUX_ZIG=/path/to/zig-0.16.0` and that directory first in `PATH`.
- **`ghostty/include/ghostty.h is missing`**: the ghostty submodule is not
  initialized. Run `git submodule update --init --recursive`.
- **`tagged launches require authenticated dev credentials`**: build with
  `--build-only` and open the app, or configure
  `~/.secrets/cmuxterm-dev.env` with `scripts/setup-team-dev.sh`.
- **Package resolution fails with `git@github.com: Permission denied
  (publickey)` on a fresh DerivedData**: the Swift package URLs are being
  rewritten to SSH. Reuse a DerivedData with a resolved `SourcePackages` cache,
  or correct the HTTPS-to-SSH rewrite in your git/SwiftPM configuration.
- **The build stops at the module merge with a function type mismatch on Xcode
  26.2/26.3**: rerun `reload.sh` with `CMUX_RELOAD_APP_EMIT_MODULE=1`.

## Cleanup

Remove only the tagged apps and DerivedData you created, and only when no active
task needs them. Leaving DerivedData in place is what makes incremental rebuilds
fast.
