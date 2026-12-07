# Making a release

The steps v0.3.0 and v0.3.1 took, in order. Ask before each step that publishes: the pull request, the tag push and the GitHub release.

`master` is protected on GitHub: changes reach it only through a pull request, merged by rebase or squash. So the release's own commits (version, screenshots, notes) go on a `release-<version>` branch, and the tag goes on master once they've been merged.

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
   - `git push -u origin release-<version>`, then `gh pr create --title "Release <version>"`. The checks run on it.
   - Merge it by rebase (`gh pr merge --rebase --delete-branch`), then `git switch master && git pull --ff-only`.
   - A rebase merge gives the commits new hashes: build and tag from master as pulled, not from the branch.
6. **Build:**
   - `make clean && make win32 win64` gives `dist/boxclip-<version>.love` and `dist/win32|win64/boxclip-<version>-win32|win64.zip`.
   - The Windows builds download LÖVE 11.5 (needs `wget`).
   - `dist/` is never committed.
7. **Tag:** `git tag -m "Boxclip <version>" v<version>` on master's release-notes commit (tags are signed, so they need a message), then `git push origin v<version>`. The ruleset covers branches, not tags.
8. **GitHub release:** the version's changelog section, as a notes file.
   ```sh
   gh release create v<version> --prerelease --title "Boxclip <version>" --notes-file <notes.md> \
     dist/boxclip-<version>.love dist/win32/boxclip-<version>-win32.zip dist/win64/boxclip-<version>-win64.zip
   ```
   - It's a pre-release while `build` is `-alpha`.
   - Check the result with `gh release view v<version>`.
9. **Back to development:** bump `version` in `src/conf.lua` to the next patch ("Bump version to 0.3.1 for development") on a branch, and land it by pull request like any other change.
