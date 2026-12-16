#!/usr/bin/env bash

faillock_conf="/etc/security/faillock.conf"
expected_value=5
# only active (not commented) settings count
if grep -Pq '^\s*deny\s*=\s*([0-9]+)' "$faillock_conf"; then
	current_value=$(grep -Po '^\s*deny\s*=\s*\K[0-9]+' "$faillock_conf" | tail -n 1)
else
	echo "ERROR: deny is not set in $faillock_conf."
	exit 1
fi
if ((current_value >= 1 && current_value <= expected_value)); then
	exit 0
else
	echo "ERROR: deny=$current_value is not between 1 and $expected_value"
	exit 1
fi
