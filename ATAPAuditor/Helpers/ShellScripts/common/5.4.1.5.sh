#!/usr/bin/env bash

expected_inactive_days=45

# INACTIVE has to be 45 days or less, -1 (disabled) is not compliant
default_inactive=$(/usr/sbin/useradd -D | grep -Po '^\s*INACTIVE\s*=\s*\K-?[0-9]+')
if [[ -n "$default_inactive" ]] && ((default_inactive >= 0 && default_inactive <= expected_inactive_days)); then
	echo "Default inactivity period is correct."
else
	echo "Default inactivity period is incorrect."
	exit 1
fi

while IFS=: read -r username password lastchg min max warn inactive_days expire; do
	if [[ -z "$inactive_days" || "$inactive_days" == " " ]]; then
		continue
	fi

	if [[ "$inactive_days" -gt $expected_inactive_days || "$inactive_days" -lt 0 ]]; then
		echo "User $username exceeds policy."
		exit 1
	fi
done </etc/shadow
exit 0
