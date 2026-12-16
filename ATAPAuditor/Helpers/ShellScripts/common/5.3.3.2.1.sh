#!/usr/bin/env bash

# Configuration files to check
FILE="/etc/security/pwquality.conf"
CONF_DIR="/etc/security/pwquality.conf.d"
# Pattern to search for
PATTERN="difok"

# Extract the values of all active (not commented) settings of difok
VALUES=$(grep -Ehs "^[[:space:]]*$PATTERN\s*=" "$FILE" "$CONF_DIR"/*.conf | sed -E 's/^[^=]*=\s*//; s/\s+$//')

# If the pattern is not found
if [ -z "$VALUES" ]; then
	echo "Pattern $PATTERN not found."
	exit 1
fi

# Every active setting has to be valid
while IFS= read -r VALUE; do
	# If the value is not a valid number
	if ! [[ "$VALUE" =~ ^[0-9]+$ ]]; then
		echo "No valid value for $PATTERN found."
		exit 1
	fi
	# Compare the extracted value with 2
	if [ "$VALUE" -lt 2 ]; then
		echo "The value of $PATTERN ($VALUE) is less than 2."
		exit 1
	fi
done <<<"$VALUES"

echo "The value of $PATTERN is valid (>= 2)."
exit 0
