# Review notes — Increment 4.95

- Renumbered to Increment 4.95 / ADR 0378 on isolated replay. Originally local 4.94 / ADR 0377 because 4.93 / ADR 0376 is
  reserved for the sibling prefab-expansion clone. Please renumber
  on isolated replay if the foundation tip has moved.
- `PrefabAssetBrowser` is hosted directly in the rail (the browsing
  surface of `PrefabAssetLibraryPanel`) so the 720 px ExpansionTile
  wrapper does not overflow the rail. The official panel title and
  honesty copy are preserved.
- Play/pause is a local preview-state toggle. There is no device
  playback clock and no autoplay on load.
- Do not mark I-025, I-055, I-061, V-026, or I-008 complete when
  merging. Do not rewrite FoundationApp. Do not replace the shared
  preview library.
