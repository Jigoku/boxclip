# Making a release

The steps v0.3.0 and v0.3.1 took, in order. Ask before each step that publishes: the push to master, the tag push and the GitHub release.

The release's own commits (version, screenshots, notes) go on a `release-<version>` branch, fast-forwarded onto master and pushed; the tag goes on master. On GitHub, `master` refuses force pushes and merge commits.

1. **Check master, then branch:**
   - It's clean, up to date with origin, and has the submodules (`git submodule update --init --recursive`).
   - `git switch -c release-<version>` for the steps up to 4.
   - The version in `src/conf.lua` is the one to release (`version = "0.3.0"`, `build = "-alpha"`). If not, commit the change ("Set version to 0.3.0").
2. **README screenshots:** if they no longer match the game, retake them (`screenshots/*.jpg`, with the `boxclip-screens` skill).
3. **Test:** `tests/run.sh all`, the one time it's run as a whole. Every test should pass, with known failures only as before.
4. **Release notes** come from `CHANGELOG.md`'s Unreleased section.
   - Rename the section to the version and date, add a new empty Unreleased above it, and delete the previous release's section (its notes are on its GitHub release). Commit, so the tag includes the notes.
   - Write them for players: what's new to play, the editor, settings, and fixes. Leave out refactors and tests.
   - Before saying anything is "new", check the previous tag has none of it: `git show v<previous>:<path>`, or `git log v<previous>..`. In 0.3.0, hopper, the night theme and snow were wrongly called new.
5. **Merge:**
   - `git switch master && git merge --ff-only release-<version>` (rebase the branch onto master first if master moved on), then `git push origin master`. The checks run on the push.
   - Delete the branch: `git branch -d release-<version>`.
6. **Tag:** `git tag -m "Boxclip <version>" v<version>` on master's release-notes commit (tags are signed, so they need a message), then `git push origin v<version>`. The ruleset covers branches, not tags.
7. **Build and draft:** the pushed tag runs `.github/workflows/release.yml` (Actions tab, or `gh run watch`). It:
   - fails if the tag isn't `v` + `version` from `src/conf.lua`, or `CHANGELOG.md` has no section for it;
   - runs the syntax and code map checks, then `make all`: `boxclip-<version>.love` and the win32 and win64 zips (with LÖVE 11.5);
   - writes `SHA256SUMS` and the notes: the version's changelog section, then a "Which download" note;
   - creates a **draft** release with them, a pre-release while `build` is `-alpha` or `-beta`. It won't touch a release that already exists.

   Before a release, try it with a dry run: `gh workflow run release.yml`, then `gh run download` the files and notes (no release is made).
   If the workflow can't run, build locally (`make clean && make all`, needs `wget`; `dist/` is never committed) and `gh release create` by hand, with the same notes.
8. **Publish:** check the draft (`gh release view v<version>`: notes, the four files), then publish it: `gh release edit v<version> --draft=false`, or on the web.
9. **Back to development:** bump `version` in `src/conf.lua` to the next patch ("Bump version to 0.3.1 for development") on a branch, and land it on master like any other change.
