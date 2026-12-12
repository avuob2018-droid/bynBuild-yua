#!/usr/bin/env bash
set -euo pipefail
mkdir -p android/app/src/main/kotlin/com/freeghostx
cp native/MainActivity.kt android/app/src/main/kotlin/com/freeghostx/MainActivity.kt
python3 tool/patch_android_gradle.py
