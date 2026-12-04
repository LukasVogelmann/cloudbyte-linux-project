#!/bin/bash
# analyse-logs.sh: CloudByte Solutions log analysis script
# Author: Lukas Vogelmann-Lyon
# Created: 2026-11-27
# Purpose: Analyze logs for CloudByte Solutions and write a report to /logs/reports
# Usage: sudo bash analyse-logs.sh

set -eo pipefail

# --- Sudo guard -----------------------------------------------------------
if [ "$EUID" -ne 0 ]; then
    echo "Error: analyse-logs.sh must be run as root."
    echo "Hint: sudo bash $0"
    exit 1
fi


# --- Config ---------------------------------------------------------------
SOURCE=/logs/cloudbyte-app.log
REPORT_DIR=/logs/reports

{
# -- Ensure report directory exists ---------------------------------------
mkdir -p "$REPORT_DIR"

# --- Header ----------------------------------------------------------------
echo "=== CloudByte Solutions Log Analysis ==="
echo "Source log: $SOURCE"
echo "Total number of log entries: $(wc -l < "$SOURCE")"

# --- Count by severity ----------------------------------------------------
echo "Counting log entries by severity ..."
awk '{ print $3 }' "$SOURCE" | sort | uniq -c

# --- Busiest hours analysis ----------------------------------------------
echo "Analyzing busiest hours ..."
awk '{ print $2 }' "$SOURCE" | cut -c1-2 | sort | uniq -c | sort -rn | head -1 

# --- Critical errors analysis --------------------------------------------
echo "Analyzing critical errors ..."
grep "\[CRITICAL\]" "$SOURCE" || echo "No critical errors found."
} | tee "$REPORT_DIR/log-analysis-$(date +%F-%H%M%S).txt"
