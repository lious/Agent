#!/bin/sh
# Larger-than-default headless viewport so existing Flutter Web widget tests
# can hit on-screen controls. Reuses the boxed Chrome wrapper flags.
exec /workspace/toolchains/browser/chrome-test --window-size=1920,1080 --force-device-scale-factor=1 "$@"
