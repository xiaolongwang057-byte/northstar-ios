#!/bin/bash
set -euo pipefail
echo "=== ci_post_clone.sh: generating Xcode project with XcodeGen ==="
export HOMEBREW_NO_AUTO_UPDATE=1
if ! command -v xcodegen >/dev/null 2>&1; then
  brew install xcodegen
fi
cd "$CI_PRIMARY_REPOSITORY_PATH"
xcodegen generate --spec project.yml
echo "=== verifying shared scheme exists ==="
ls -la NorthStar.xcodeproj/xcshareddata/xcschemes/NorthStar.xcscheme
test -f NorthStar.xcodeproj/xcshareddata/xcschemes/NorthStar.xcscheme
echo "=== shared scheme verified ==="
