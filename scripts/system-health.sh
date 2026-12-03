#!/bin/bash
# system-health.sh: snapshot CloudByte server health into a timestamped report.
# Author:  Lukas Vogelmann-Lyon
# Created: 2026-12-03
# Purpose: Capture uptime/load, memory, disk, the top processes, service status,
#          and logged-in users; format with printf; write to /logs/health-reports/
#          and print it. (Alerts and archiving added in later steps.)
# Usage:   sudo bash system-health.sh

set -eo pipefail

# --- Sudo guard -----------------------------------------------------------
if [ "$EUID" -ne 0 ]; then
    echo "Error: system-health.sh must be run as root (it writes to /logs)."
    echo "Hint: sudo bash $0"
    exit 1
fi

# --- Config ---------------------------------------------------------------
REPORT_DIR=/logs/health-reports
ARCHIVE_DIR="$REPORT_DIR/archive"
mkdir -p "$ARCHIVE_DIR"
REPORT="$REPORT_DIR/health-$(date +%F-%H%M%S).txt"
SERVICES="crond sshd"
DISK_THRESHOLD=80
disk_use=$(df --output=pcent / | tail -1 | tr -d ' %')
zombies=$(ps -eo stat= | grep -c '^Z' || true)

{
    # --- Header ---------------------------------------------------------------
    printf '%s\n' "=== CloudByte system health: $(date) ==="
    printf '%s\n' "Host: $(hostname)"
    printf '\n'

    # --- Uptime and load ------------------------------------------------------
    printf '%s\n' "--- Uptime and load ---"
    uptime
    printf '\n'

    # --- Memory ---------------------------------------------------------------
    printf '%s\n' "--- Memory ---"
    free -h
    printf '\n' 

    # --- Disk -----------------------------------------------------------------
    printf '%s\n' "--- Disk ---"
    df -h
    printf '\n'

    # --- Top processes by CPU -------------------------------------------------
    printf '%s\n' "--- Top processes by CPU ---"
    ps aux --sort=-%cpu | head -n 10
    printf '\n'

    # --- Services -------------------------------------------------------------
    printf '%s\n' "--- Services ---"
    for svc in $SERVICES; do
        printf '%-12s %s\n' "$svc" "$(systemctl is-active "$svc")"
    done
    printf '\n'

    # --- Logged-in users ------------------------------------------------------
    printf '%s\n' "--- Logged-in users ---"
    who
    printf '\n'

    # --- Alerts -----------------------------------------------------------------
    printf '%s\n' "--- Alerts ---"
    alert_count=0

    # --- Check thresholds --------------------------------------------------------
    if [ "$disk_use" -gt "$DISK_THRESHOLD" ]; then
        printf '⚠️  Disk usage is above %d%%: %d%%\n' "$DISK_THRESHOLD" "$disk_use"
        alert_count=$((alert_count + 1))
    fi

    # --- Check for zombie processes -------------------------------------------------
    if [ "$zombies" -gt 0 ]; then
        printf '⚠️  There are %d zombie processes\n' "$zombies"
        alert_count=$((alert_count + 1))
    fi

    # --- Check service status -------------------------------------------------
    for svc in $SERVICES; do
        if ! systemctl is-active --quiet "$svc"; then
            printf '⚠️  Service %s is down\n' "$svc"
            alert_count=$((alert_count + 1))
        fi
    done

    # --- Final alert summary -------------------------------------------------
    if [ "$alert_count" -eq 0 ]; then
        printf '✅ No alerts. All checks within thresholds.\n'
    fi


} | tee "$REPORT"


# --- Archive reports older than a week ------------------------------------
find "$REPORT_DIR" -maxdepth 1 -name 'health-*.txt' -mtime +7 -exec mv {} "$ARCHIVE_DIR"/ \;
