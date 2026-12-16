#!/bin/bash

file="/etc/shells"

if [[ ! -e "$file" ]]; then
    exit 0
fi

mode=$(stat -c "%a" "$file")
uid=$(stat -c "%u" "$file")
gid=$(stat -c "%g" "$file")

# mode has to be 644 or more restrictive (no permission bits outside of 0644 set)
if [[ $((8#$mode & ~8#644)) -eq 0 && "$uid" -eq 0 && "$gid" -eq 0 ]]; then
    exit 0
else
    exit 1
fi

