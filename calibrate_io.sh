#!/bin/bash
# Calibrate I/O baseline for OpenCode processes
# Run this when OpenCode is IDLE (not generating tokens)
# It measures rchar delta over 10 seconds to find the noise floor

echo "=== OpenCode I/O Calibration ==="
echo "Make sure OpenCode is IDLE (no active generation)"
echo ""

# Find opencode PIDs (exclude this script and stats)
PIDS=$(pgrep -af "opencode" | grep -v "pgrep\|opencode_stats\|calibrate" | awk '{print $1}')

if [ -z "$PIDS" ]; then
    echo "No opencode processes found. Start OpenCode first."
    exit 1
fi

echo "Found PIDs: $PIDS"
echo ""

# Also find child PIDs
ALL_PIDS="$PIDS"
for pid in $PIDS; do
    CHILDREN=$(pgrep -P "$pid" 2>/dev/null)
    if [ -n "$CHILDREN" ]; then
        ALL_PIDS="$ALL_PIDS $CHILDREN"
    fi
done

echo "All PIDs (including children): $ALL_PIDS"
echo ""
echo "Sampling for 10 seconds..."
echo ""

declare -A PREV_RCHAR
declare -A DELTAS

# Read initial rchar values
for pid in $ALL_PIDS; do
    if [ -f "/proc/$pid/io" ]; then
        PREV_RCHAR[$pid]=$(grep "^rchar:" "/proc/$pid/io" 2>/dev/null | awk '{print $2}')
    fi
done

# Sample every second for 10 seconds
for i in $(seq 1 10); do
    sleep 1
    MAX_BPS=0
    for pid in $ALL_PIDS; do
        if [ -f "/proc/$pid/io" ]; then
            CUR=$(grep "^rchar:" "/proc/$pid/io" 2>/dev/null | awk '{print $2}')
            PREV=${PREV_RCHAR[$pid]:-0}
            if [ "$PREV" -gt 0 ] 2>/dev/null; then
                BPS=$((CUR - PREV))
                if [ "$BPS" -gt "$MAX_BPS" ]; then
                    MAX_BPS=$BPS
                fi
            fi
            PREV_RCHAR[$pid]=$CUR
        fi
    done
    DELTAS[$i]=$MAX_BPS
    printf "  tick %2d: max rchar delta = %d bytes/s\n" "$i" "$MAX_BPS"
done

echo ""
echo "=== Results ==="

# Calculate stats
SUM=0
MAX=0
MIN=999999999
for i in $(seq 1 10); do
    V=${DELTAS[$i]}
    SUM=$((SUM + V))
    if [ "$V" -gt "$MAX" ]; then MAX=$V; fi
    if [ "$V" -lt "$MIN" ]; then MIN=$V; fi
done
AVG=$((SUM / 10))

echo "  Min:  $MIN bytes/s"
echo "  Max:  $MAX bytes/s"
echo "  Avg:  $AVG bytes/s"
echo ""
echo "Current threshold in _updateRate: 1000 bytes/s"
echo ""
if [ "$MAX" -gt 1000 ]; then
    SUGGESTED=$(( (MAX * 3 / 1000 + 1) * 1000 ))
    echo "RECOMMENDATION: OpenCode idle I/O is above 1000."
    echo "  Suggested threshold: $SUGGESTED bytes/s (3x max idle)"
    echo ""
    echo "To apply: edit main.qml _updateRate() or add a per-service threshold"
else
    echo "Current threshold of 1000 looks fine for OpenCode."
fi
