#!/bin/sh
set -eu
mkdir -p dist/assets dist/admin dist/staff
cp index.html styles.css config.js app.js _headers dist/
cp assets/collection.css dist/assets/

cp admin/index.html dist/admin/
cp staff/index.html dist/staff/
