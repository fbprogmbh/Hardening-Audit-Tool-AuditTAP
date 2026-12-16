#!/usr/bin/env bash

faillock_conf="/etc/security/faillock.conf"
expected_value=900
value="unlock_time"
# only active (not commented) settings count
regex_pattern="^\s*${value}\s*=\s*[0-9]+"

if grep -Eq "$regex_pattern" "$faillock_conf"; then
	current_value=$(grep -E "$regex_pattern" "$faillock_conf" | tail -n 1 | sed -E "s/.*=\s*([0-9]+).*/\1/" | tr -d ' ')
	# unlock_time = 0 (never unlock automatically) is compliant as well
	if ((current_value != 0 && current_value < expected_value)); then
		echo "ERROR: unlock_time = $current_value < $expected_value"
		exit 1
	else
		exit 0
	fi
else
	echo "ERROR: No such line found for unlock_time in $faillock_conf"
	exit 1
fi
