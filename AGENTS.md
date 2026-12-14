# QuietFeed Agent Guide

Use this order for every task:

1. Read `docs/AI_CONTEXT.md`.
2. Read `docs/PROJECT_STATE.md`.
3. Read `docs/NEXT_TASK.md`.
4. Check `git status` and relevant recent commits.
5. Use `docs/FILE_INDEX.md` and load only the relevant module document and source files.

## Working rules

- Do not scan the whole repository unless focused inspection cannot answer the task.
- Search for specific symbols before opening files.
- Inspect diffs instead of rereading unchanged code.
- Reuse the existing architecture and `docs/COMPONENT_REGISTRY.md`; do not create parallel services.
- Preserve working behavior, user data, authentication sessions, filters, playback, and routing.
- Obsidian Glass is the only application appearance. Preserve accessibility adaptations.
- Use supported public Apple APIs and existing provider capabilities. Never bypass DRM or provider restrictions.
- Never expose credentials, cookies, tokens, private URLs, or account data in logs, widgets, intents, docs, or diagnostics.
- Never fabricate implementation, test, screenshot, device, or performance results.
- Prefer Xcode tools for builds, diagnostics, tests, and Apple documentation.
- Run the smallest relevant build and test set; inspect detailed logs only on failure.
- Preserve unrelated working-tree changes.
- Keep responses and plans concise; do not repeat facts already recorded here.

## Git and CI

- Before starting: `git pull --ff-only` on `main`. After each commit: push. Never leave commits unpushed between sessions; two agents (Xcode and cloud) share `main`.
- If a push is rejected, merge `origin/main` (do not rebase pushed or shared commits) and keep both sides of doc conflicts.
- Uncommitted changes you did not make belong to the other agent, which may be mid-task in the same checkout. Never `git stash`, `checkout`, `restore`, `reset` or `clean` them. `git pull --ff-only` works with a dirty tree when the files don't overlap; stage only your own paths (`git add <path>…`, never `git add -A` or `.`). If a pull is blocked by an overlapping file, stop and tell the owner instead of moving their work aside.
- Never add `[skip ci]` (or `[ci skip]`, `[no ci]`, `[skip actions]`), including at the end of a commit message: GitHub skips the whole push when its newest commit has one. CI (`.github/workflows/iphone-pr.yml`) is the only check that runs on every push. GitHub-hosted runners lack Xcode 27.2, so they run the JS suite and skip Swift with a warning; Swift is checked locally (⌘U on a simulator) or on a self-hosted runner named in the `QUIETFEED_MACOS_RUNNER` repository variable.

## Page scripts

- Scripts injected into provider pages live in `QuietFeed/Web/Scripts/<Name>.js` and load with `BundledScript.source("<Name>")`. File names must be unique across the `QuietFeed` folder (resources are flattened).
- Keep a Swift string literal only when the script needs Swift interpolation; prefer passing values as `callAsyncJavaScript` arguments instead.
- Tests read the shipped file through `Tests/js/bundled-script.js`; `bundled-scripts.test.js` checks that every file is loaded and parses.

## Documentation after implementation

Update only affected documents:

- `docs/PROJECT_STATE.md` for status changes.
- `docs/TEST_STATUS.md` only for tests actually executed.
- The relevant `docs/modules/*.md` file.
- `docs/CHANGELOG.md` with a concise result.
- Keep `PROJECT_STATE.md` and `CHANGELOG.md` to the last two days of entries; move older ones, unchanged, into `docs/archive/`.
- Replace `docs/NEXT_TASK.md` with the next actionable task.
- Update registries/matrices only when architecture or capabilities changed.

## “Next” workflow

When the user says **Next**, follow the reading order above, implement `NEXT_TASK.md`, validate it, update documentation, create a focused commit when appropriate, and report:

```text
Phase:
Task:
Status:

Implemented:
Files:
Validation:
Commit:
Remaining issues:
Next task:
```

Documentation is a navigation aid. If it conflicts with code, verify the code and correct the documentation.
