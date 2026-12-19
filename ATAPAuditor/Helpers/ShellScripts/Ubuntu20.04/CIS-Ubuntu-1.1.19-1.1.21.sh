#!/usr/bin/env bash
# Usage: CIS-Ubuntu-1.1.19-1.1.21.sh <nodev|nosuid|noexec>
# Verifies that the given mount option is set on all mounted removable media partitions.
{
    l_option="$1" l_output="" l_output2=""
    [ -z "$l_option" ] && l_output2="$l_output2\n - No mount option to check was given"
    l_devices="$(lsblk -ln -o RM,MOUNTPOINT)" || l_output2="$l_output2\n - Unable to list block devices with lsblk"
    while read -r l_rm l_mountpoint; do
        [ "$l_rm" = "1" ] || continue
        case "$l_mountpoint" in /*) ;; *) continue ;; esac
        if findmnt -n -o OPTIONS --mountpoint "$l_mountpoint" | grep -Pq -- "(^|,)$l_option(,|$)"; then
            l_output="$l_output\n - \"$l_mountpoint\" is mounted with \"$l_option\""
        else
            l_output2="$l_output2\n - \"$l_mountpoint\" is mounted without \"$l_option\""
        fi
    done <<<"$l_devices"
    # Report results. If no failures output in l_output2, we pass
    if [ -z "$l_output2" ]; then
        [ -z "$l_output" ] && l_output="\n - No removable media partitions are mounted"
        echo -e "\n- Audit Result:\n ** PASS **\n$l_output\n"
    else
        echo -e "\n- Audit Result:\n ** FAIL **\n - Reason(s) for audit failure:\n$l_output2\n"
        [ -n "$l_output" ] && echo -e "\n- Correctly set:\n$l_output\n"
    fi
}
