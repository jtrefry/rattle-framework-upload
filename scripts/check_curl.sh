#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Start the example, send files to it with curl, and check what it saved.
# strace shows that a file is safe from a power cut before the answer goes out.
# Usage: scripts/check_curl.sh bazel-bin/photos
set -euo pipefail

program=$(realpath "$1")
folder=$(mktemp -d)
cd "$folder"
strace -f -y -qq -e trace=fsync -o synced "$program" 2> log &
tracer=$!
trap 'pkill -P "$tracer"; wait "$tracer" || true; rm -rf "$folder"' EXIT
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
name=$(sed 's/.* as //' answer)
cmp photo.jpg "uploads/$name"
# First the file, and then the folder that has its name.
[ "$(grep -oE 'uploads(/[0-9a-f]+)?>\) *= 0$' synced)" = "uploads/$name>) = 0
uploads>) = 0" ] || { echo "not safe from a power cut:"; cat synced; exit 1; }

# None of these leaves a file behind.
expect 413 -F photo=@large.jpg
expect 413 -F photo=@huge.jpg
expect 400 -F caption=x
expect 415 -d caption=x
expect 403 -H 'Origin: https://evil.test' -F photo=@photo.jpg
[ "$(find uploads -type f | wc -l)" = 1 ] || { ls uploads; exit 1; }
echo "curl's files arrived as they were sent"
