#!/usr/bin/env bash

for file in /etc/profile.d/*.sh; do
	while IFS= read -r l_umask; do
		# let the umask builtin parse the value (octal or symbolic) and print it in octal
		l_umask_octal=$(umask "$l_umask" 2>/dev/null && umask)
		# compliant if the umask is 027 or more restrictive
		if [ -n "$l_umask_octal" ] && [ $((8#$l_umask_octal & 8#027)) -eq $((8#027)) ]; then
			exit 0
		fi
	done < <(grep -Po '^\s*umask\s+\K\S+' "$file" 2>/dev/null)
done

exit 1
