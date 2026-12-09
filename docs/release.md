# Making a release

The steps v0.3.0 and v0.3.1 took, in order. Ask before each step that publishes: the push to master, the tag push and the GitHub release.

The release's own commits (version, screenshots) go on a `release-<version>` branch, fast-forwarded onto master and pushed; the tag goes on master. On GitHub, `master` refuses force pushes and merge commits.

1. **Check master, then branch:**
   - It's clean, up to date with origin, and has the submodules (`git submodule update --init --recursive`).
   - `git switch -c release-<version>` for the steps up to 3.
   - The version in `src/conf.lua` is the one to release (`version = "0.3.0"`, `build = "-alpha"`). If not, commit the change ("Set version to 0.3.0").
2. **README screenshots:** if they no longer match the game, retake them (`screenshots/*.jpg`, with the `boxclip-screens` skill).
3. **Test:** `tests/run.sh all`, the one time it's run as a whole. Every test should pass, with known failures only as before.
4. **Merge:**
   - `git switch master && git merge --ff-only release-<version>` (rebase the branch onto master first if master moved on), then `git push origin master`. The checks run on the push.
   - Delete the branch: `git branch -d release-<version>`.
5. **Tag:** `git tag -m "Boxclip <version>" v<version>` on master's last commit (tags are signed, so they need a message), then `git push origin v<version>`. The ruleset covers branches, not tags.
6. **Build and draft:** the pushed tag runs `.github/workflows/release.yml` (Actions tab, or `gh run watch`). It:
   - fails if the tag isn't `v` + `version` from `src/conf.lua`;
   - runs the syntax and code map checks, then `make all`: `boxclip-<version>.love` and the win32 and win64 zips (with LÖVE 11.5);
   - writes `SHA256SUMS` and the notes: the commit subjects since the previous tag, grouped by area (Game, Editor, Title screen, and "To sort" for subjects without one; `tests`, `tools`, `docs`, `agents` and the like left out), then a "Which download" note;
   - creates a **draft** release with them, a pre-release while `build` is `-alpha` or `-beta`. It won't touch a release that already exists.

   Before a release, try it with a dry run: `gh workflow run release.yml`, then `gh run download` the files and notes (no release is made).
   If the workflow can't run, build locally (`make clean && make all`, needs `wget`; `dist/` is never committed) and `gh release create` by hand, with notes written the same way.
7. **Publish:** edit the draft's notes on the web, then check it (`gh release view v<version>`: notes, the four files) and publish it: `gh release edit v<version> --draft=false`, or on the web.
   - Write the notes for players: what's new to play, the editor, settings, and fixes. Reword commit subjects into plain sentences, join ones about the same thing, and empty "To sort": move each line to its group or delete it. Leave out refactors.
   - Before saying anything is "new", check the previous tag has none of it: `git show v<previous>:<path>`, or `git log v<previous>..`. In 0.3.0, hopper, the night theme and snow were wrongly called new.
8. **Back to development:** bump `version` in `src/conf.lua` to the next patch ("Bump version to 0.3.1 for development") on a branch, and land it on master like any other change.
