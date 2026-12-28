#!/bin/bash
# Xcode Cloud 官方钩子：克隆代码后自动生成 Xcode 工程（含共享 Scheme）
set -e
echo "=== ci_post_clone.sh: generating Xcode project with XcodeGen ==="
export HOMEBREW_NO_AUTO_UPDATE=1
if ! command -v xcodegen >/dev/null 2>&1; then
  brew install xcodegen
fi
cd "$CI_PRIMARY_REPOSITORY_PATH"
xcodegen generate --spec project.yml
echo "=== xcodegen done; listing shared schemes ==="
ls -la NorthStar.xcodeproj/xcshareddata/xcschemes/ || true
