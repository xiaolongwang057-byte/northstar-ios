#!/bin/bash
set -e
echo "=== ci_pre_xcodebuild.sh environment ==="
echo "Scheme: $CI_XCODEBUILD_SCHEME"
echo "BundleID target: com.alphapulse.northstar"
xcodebuild -version
