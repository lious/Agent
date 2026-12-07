# GitHub Actions workflow drafts (Phase 40 / ADR 0568)

`android-commercial.yml` is the standard `ubuntu-latest` Android commercial CI
(workflow_dispatch + path-filtered push on `feat/studio-foundation-20261125`).

## Why it is not under `.github/workflows/` yet

Pushing files under `.github/workflows/` requires a GitHub token with the
**`workflow` scope**. The current `gh` OAuth token only has `gist`, `read:org`,
`repo`, so git rejects creating/updating workflow files.

## Install

With a credential that has `workflow` scope:

```bash
mkdir -p .github/workflows
cp tools/3platform/github-workflows/android-commercial.yml .github/workflows/
git add .github/workflows/android-commercial.yml
git commit -m "ci(android): enable android-commercial workflow (ADR 0568)"
git push
gh workflow run android-commercial.yml --ref feat/studio-foundation-20261125
```

Actions emulator success ≠ official 真机 acceptance. No larger runners.
