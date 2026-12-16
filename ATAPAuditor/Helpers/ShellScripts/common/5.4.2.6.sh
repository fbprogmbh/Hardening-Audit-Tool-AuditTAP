#!/usr/bin/env bash

# Every umask set in root's bash startup files has to be 027 or more restrictive.
# The files are not sourced: e.g. Ubuntu's /root/.bashrc returns early in non-interactive shells,
# so the umask of this shell would just be the inherited one.
l_output=""
while IFS= read -r l_umask; do
	# let the umask builtin parse the value (octal or symbolic) and print it in octal
	l_umask_octal=$(umask "$l_umask" 2>/dev/null && umask)
	if [ -z "$l_umask_octal" ] || [ $((8#$l_umask_octal & 8#027)) -ne $((8#027)) ]; then
		l_output="$l_output $l_umask"
	fi
done < <(grep -Phos '^\s*umask\s+\K\S+' /root/.bash_profile /root/.bashrc)

if [ -n "$l_output" ]; then
	echo "root umask is less restrictive than 027:$l_output"
	exit 1
fi
exit 0
