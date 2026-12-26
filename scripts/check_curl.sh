#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Start the example, send files to it with curl, and check what it saved.
# Usage: scripts/check_curl.sh bazel-bin/photos
set -euo pipefail

program=$(realpath "$1")
folder=$(mktemp -d)
cd "$folder"
"$program" 2> log &
server=$!
trap 'kill "$server"; rm -rf "$folder"' EXIT
for _ in $(seq 50); do
  curl -sf localhost:8080/ > page && break
  sleep 0.1
done
grep -q 'enctype="multipart/form-data"' page

expect() {
  local status=$1
  shift
  local got
  got=$(curl -s -o answer -w '%{http_code}' "$@" localhost:8080/photos)
  [ "$got" = "$status" ] || { echo "expected $status, got $got for $*:"; cat answer; exit 1; }
}

head -c 4900000 /dev/urandom > photo.jpg
head -c 5100000 /dev/urandom > large.jpg
head -c 20000000 /dev/zero > huge.jpg

# The bytes arrive as they are, and the visitor's file name is not used.
expect 200 -F 'caption=My "best" photo' -F 'photo=@photo.jpg;filename=../../photo.jpg'
grep -q '^My "best" photo: 4900000 bytes' answer
cmp photo.jpg "uploads/$(sed 's/.* as //' answer)"

# None of these leaves a file behind.
expect 413 -F photo=@large.jpg
expect 413 -F photo=@huge.jpg
expect 400 -F caption=x
expect 415 -d caption=x
expect 403 -H 'Origin: https://evil.test' -F photo=@photo.jpg
[ "$(find uploads -type f | wc -l)" = 1 ] || { ls uploads; exit 1; }
echo "curl's files arrived as they were sent"
