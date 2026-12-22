#!/bin/bash
# Pack the update that `shimboot-update` downloads: out/shimboot-update.tar.gz.
# To release: set VERSION, run this, commit, push, then
#   nightly (X.Y.Z-nightly.N):
#     gh release create "v$(cat VERSION)" out/shimboot-update.tar.gz --prerelease --notes "..."
#   main (X.Y.Z, tested, with a new image):
#     gh release create "v$(cat VERSION)" out/shimboot-update.tar.gz --notes "..."
# Never leave --prerelease out for a nightly: everyone would get it.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p out
COPYFILE_DISABLE=1 tar --no-xattrs --uid 0 --gid 0 --uname root --gname root --exclude .DS_Store --exclude '._*' -czf out/shimboot-update.tar.gz VERSION overlay
tar -tzf out/shimboot-update.tar.gz | grep -q '^overlay/opt/shimboot-install-files.sh$'
echo "out/shimboot-update.tar.gz: version $(cat VERSION)"
