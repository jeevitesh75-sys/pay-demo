#!/usr/bin/env bash
# Vercel build: download Flutter, then build the website
set -e
if [ ! -d _flutter ]; then git clone --depth 1 -b 3.50.4 https://github.com/flutter/flutter.git _flutter; fi
git config --global --add safe.directory "$PWD/_flutter"
export PATH="$PWD/_flutter/bin:$PATH"
flutter config --enable-web --no-analytics
flutter build web --release
