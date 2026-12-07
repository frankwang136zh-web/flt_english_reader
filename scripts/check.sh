#!/usr/bin/env bash
# Run the same quality gates as CI from any working directory.
set -euo pipefail
cd "$(dirname "$0")/.."
flutter pub get --enforce-lockfile
flutter analyze --fatal-infos
flutter test --coverage
