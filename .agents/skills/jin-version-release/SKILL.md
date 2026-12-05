---
name: jin-version-release
description: Publish a stable Jin release (MAJOR.MINOR.PATCH). Packages the app, signs the Sparkle appcast, tags, pushes, and creates the GitHub release. Use when asked to ship or republish a Jin version.
---

# Jin version release

`Packaging/release.sh` validates every precondition (branch, clean tree, auth, signing, appcast URL) and stops at the first failure. Don't work around a failure; fix the cause.

1. `bash Packaging/release.sh context <version>` writes the merged-PR list and a notes template to `/tmp`.
2. Write `/tmp/jin-release-notes.md` from the template: `## What's Changed`, one bullet per merged user-facing PR, then the `**Full Changelog**` line. Write it in English unless the user asks for another language.
3. Run `bash Packaging/release.sh publish <version> /tmp/jin-release-notes.md`. `DRY_RUN=1` previews the run. Set `REPLACE_EXISTING=1` only when the user explicitly asks to republish an existing version.
4. Confirm that `gh release view v<version>` lists `Jin-<version>.zip`.
