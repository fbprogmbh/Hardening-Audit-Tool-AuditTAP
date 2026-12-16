#!/usr/bin/env bash

for file in /etc/pam.d/password-auth /etc/pam.d/system-auth; do
	if [[ ! -f "$file" ]]; then
		echo "File $file does not exist. Test failed."
		exit 1
	fi

	if grep -Pq -- '^\h*password\h+([^#\n\r]+)\h+pam_pwhistory\.so\h+([^#\n\r]+\h+)?use_authtok\b' "$file"; then
		echo "pam_pwhistory.so includes use_authtok in $file."
	else
		echo "pam_pwhistory.so does not include use_authtok in $file. Test failed."
		exit 1
	fi
done

exit 0
