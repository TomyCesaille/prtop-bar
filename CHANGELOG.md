# Changelog

PrtopBar's user-facing changes, newest first. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.0] - 2026-12-18

The first release.

### Added

- A menu bar item that counts your open merge requests and pull requests, with a
  filled `!N` when N of them are on you, a dot when something changed since you
  last looked, and a different symbol when a forge does not answer or prtop
  fails.
- A popover that groups them by whose move it is, as prtop's marks say, with
  the merged ones on the way to production below. A stacked merge request sits
  under the one it builds on. ⌃⌥P opens it from anywhere.
- **Since you last looked**: each merge request that changed since you last
  opened the popover, before and after.
- A banner when an open merge request turns to you.
- A Homebrew formula, `TomyCesaille/tap/prtop-bar`, started at login by
  `brew services start prtop-bar`.

[Unreleased]: https://github.com/TomyCesaille/prtop-bar/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/TomyCesaille/prtop-bar/releases/tag/v0.1.0
