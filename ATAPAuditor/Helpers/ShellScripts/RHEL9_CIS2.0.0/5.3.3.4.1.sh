#!/usr/bin/env bash

for file in /etc/pam.d/password-auth /etc/pam.d/system-auth; do
	if [[ ! -f "$file" ]]; then
		echo "File $file does not exist. Test failed."
		exit 1
	fi

	if grep -Pq -- '^\h*(auth|account|password|session)\h+([^#\n\r]+\h+)?pam_unix\.so\h+([^#\n\r]+\h+)?nullok\b' "$file"; then
		echo "pam_unix.so includes nullok in $file. Test failed."
		exit 1
	else
		echo "pam_unix.so does not include nullok in $file."
	fi
done

exit 0
