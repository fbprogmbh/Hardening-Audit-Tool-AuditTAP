#!/usr/bin/env bash

# Debian/Ubuntu: /etc/pam.d/common-password, RHEL: /etc/pam.d/system-auth and /etc/pam.d/password-auth
files_to_check=()
for file in /etc/pam.d/common-password /etc/pam.d/system-auth /etc/pam.d/password-auth; do
	[ -f "$file" ] && files_to_check+=("$file")
done
if [ ${#files_to_check[@]} -eq 0 ]; then
	echo "No PAM password configuration file found."
	exit 1
fi

for file in "${files_to_check[@]}"; do
	if ! grep -Pq '^\h*password\h+[^#\n\r]+\h+pam_pwhistory\.so\h+([^#\n\r]+\h+)?use_authtok\b' "$file"; then
		echo "pam_pwhistory.so with use_authtok not found in $file."
		exit 1
	fi
done
exit 0
