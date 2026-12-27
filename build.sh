#!/bin/sh
set -eu
mkdir -p dist/assets
cp index.html styles.css config.js app.js _headers dist/
cp assets/collection.css dist/assets/
