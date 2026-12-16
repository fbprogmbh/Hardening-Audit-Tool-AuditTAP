#!/usr/bin/env bash

# Configuration files
FILE="/etc/security/pwquality.conf"
CONF_DIR="/etc/security/pwquality.conf.d"
# what we look for
PATTERN="enforce_for_root"

# Search for an active (not commented) setting, regardless of its case
if grep -Eqis "^[[:space:]]*$PATTERN\b" "$FILE" "$CONF_DIR"/*.conf; then
	exit 0
fi
exit 1
