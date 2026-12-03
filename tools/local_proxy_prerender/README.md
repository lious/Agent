# Local high-res proxy + smart timeline prerender E2E

Synthesizes a real 3840×2160 clip under `/tmp/studio_proxy_prerender_e2e`,
builds a 960×540 quarter proxy, runs two-segment prerender with dirty-only
re-render of segment 2, and prints `E2E OK`.

```bash
bash tools/local_proxy_prerender/run_e2e_verify.sh
```
