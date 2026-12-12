#!/bin/bash
# Check the file, never echo matched strings or absolute paths into CI logs.
set -euo pipefail
[[ $# == 1 && -f "$1" && ! -L "$1" ]]
if LC_ALL=C /usr/bin/grep -aqE '/Users/|/home/|/private/var/folders/|/Volumes/[^/]+/Users/' "$1"; then
    echo 'Local build path in executable. Distribution stopped.' >&2
    exit 1
else
    [[ $? == 1 ]] || exit 2
fi
