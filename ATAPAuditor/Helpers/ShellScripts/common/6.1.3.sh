#!/usr/bin/env bash

# Debian/Ubuntu: /etc/aide/aide.conf, RHEL: /etc/aide.conf
config_file=""
for file in /etc/aide/aide.conf /etc/aide.conf; do
	if [ -f "$file" ]; then
		config_file="$file"
		break
	fi
done
pattern=("/sbin/auditctl" "/sbin/auditd" "/sbin/ausearch" "/sbin/aureport" "/sbin/autrace" "/sbin/augenrules")
if [ -z "$config_file" ]; then
	echo "AIDE configuration file not found."
	exit 1
fi

for line in "${pattern[@]}"; do
	# commented lines do not count
	regex_pattern="^\s*${line}\b"
	if ! grep -Eq "$regex_pattern" "$config_file"; then
		exit 1
	fi
done
exit 0
