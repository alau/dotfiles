#!/bin/sh
# Print a waybar JSON line every few seconds with a sparkline of recent CPU
# or memory use, e.g. "CPU ▁▁▂▅▇▃". The tooltip shows the current value.
# Usage: sparkline.sh cpu|memory
set -eu
samples=20
interval=3

# Each sampler sets $pct. They run in this shell, not a $(...) subshell, so
# the CPU sampler keeps its counters between calls.
prev_total=0
prev_idle=0
sample_cpu() {
    # Percent busy since the previous call, from the aggregate line.
    read -r _ user nice system idle iowait irq softirq steal _ < /proc/stat
    total=$((user + nice + system + idle + iowait + irq + softirq + steal))
    idle=$((idle + iowait))
    dt=$((total - prev_total))
    di=$((idle - prev_idle))
    prev_total=$total
    prev_idle=$idle
    pct=$((dt > 0 ? 100 * (dt - di) / dt : 0))
}

sample_memory() {
    pct=$(awk '/^MemTotal:/ { t = $2 } /^MemAvailable:/ { a = $2 }
               END { printf "%d", 100 * (t - a) / t }' /proc/meminfo)
}

case "${1:-}" in
    cpu)    label=CPU sample=sample_cpu ;;
    memory) label=MEM sample=sample_memory ;;
    *) echo "usage: $0 cpu|memory" >&2; exit 2 ;;
esac

# Start full of zeros, so the graph is its full width from the first line
# instead of growing for the first minute.
history=''
i=0
while [ "$i" -lt "$samples" ]; do
    history="$history 0"
    i=$((i + 1))
done
while :; do
    $sample
    # Keep the newest $samples values, oldest first.
    history=$(echo $history $pct | awk -v n="$samples" \
        '{ for (i = (NF > n ? NF - n + 1 : 1); i <= NF; i++) printf "%s ", $i }')
    echo "$history" | awk -v label="$label" -v pct="$pct" '{
        split("▁ ▂ ▃ ▄ ▅ ▆ ▇ █", bar, " ")
        line = ""
        for (i = 1; i <= NF; i++) line = line bar[int($i * 7 / 100) + 1]
        printf "{\"text\": \"%s %s\", \"tooltip\": \"%s %d%%\"}\n", label, line, label, pct
    }'
    sleep "$interval"
done
