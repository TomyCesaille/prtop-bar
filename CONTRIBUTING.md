# Contributing

Bug reports and pull requests are welcome. [AGENTS.md](AGENTS.md) describes the
layout and the rules the code holds to; read it before a change of any size.

## Set up

PrtopBar needs macOS 14 or later and a Swift 6 toolchain: Xcode, or the Command
Line Tools (`xcode-select --install`). It reads `prtop --json`, so a
[prtop](https://github.com/TomyCesaille/prtop) 0.5.0 or later signed in to your
forges shows your own merge requests; `--demo` needs neither.

```bash
git clone https://github.com/TomyCesaille/prtop-bar
cd prtop-bar
swift build
.build/debug/PrtopBar --demo    # prtop's made-up merge requests, one step per fetch
```

`scripts/install.sh` builds `PrtopBar.app` into `~/Applications` and starts it at
every login with a launch agent; `scripts/uninstall.sh` removes both. Stop a
Homebrew install first (`brew services stop prtop-bar`), or two PrtopBars share
the menu bar.

To have PrtopBar run a prtop checkout rather than the `prtop` on your PATH, set
its command from the gear menu, or:

```bash
defaults write io.github.tomycesaille.PrtopBar prtopCommand 'uv run --project ~/src/prtop prtop'
defaults delete io.github.tomycesaille.PrtopBar prtopCommand    # back to prtop
```

## Check a change

```bash
swift build
swift test
scripts/build-app.sh
```

CI runs the same on macOS. A change to what the popover or the menu bar item
shows redraws the images under `docs/public/`:

```bash
.build/debug/PrtopBar --snapshot docs/public
```

## Pull requests

- One change per pull request, with tests for the behaviour it adds or fixes.
- Name tests after what the user sees: `anMrTurningMergeableIsUnseenAndCallsForABanner`,
  not `testUpdateReturnsRows`.
- Title commits and pull requests with Conventional Commits: `feat:`, `fix:`,
  `refactor:`, `docs:`, `chore:`.
- Note user-facing changes under `Unreleased` in [CHANGELOG.md](CHANGELOG.md).

## Release

1. Date the changelog's `Unreleased` section and set `CFBundleShortVersionString`
   in `Resources/Info.plist` to the new version, in one pull request.
2. Once it merges and CI is green on `main`, tag the merge commit `vX.Y.Z` and
   publish a GitHub release from the changelog section.
3. The tag runs the Homebrew workflow, which opens the formula update in
   [TomyCesaille/homebrew-tap](https://github.com/TomyCesaille/homebrew-tap).
