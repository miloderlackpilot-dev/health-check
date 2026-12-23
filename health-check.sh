#!/bin/sh
# Machine Health Check: read-only POSIX sh diagnostics for Linux, Alpine and iSH.
VERSION=1.0.0
HOST=$(hostname 2>/dev/null || uname -n 2>/dev/null || echo unknown)
OS=$(uname -s 2>/dev/null || echo unknown)
KERNEL=$(uname -r 2>/dev/null || echo unknown)
ARCH=$(uname -m 2>/dev/null || echo unknown)
ISSUES=0; WARNINGS=0; CHECKS=0
red() { printf '\033[31m%s\033[0m' "$*"; }
yellow() { printf '\033[33m%s\033[0m' "$*"; }
green() { printf '\033[32m%s\033[0m' "$*"; }
bold() { printf '\033[1m%s\033[0m' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }
section() { printf '\n'; bold "$1"; printf '\n%s\n' '------------------------------------------------------------'; }
record() {
  status=$1; label=$2; detail=$3; CHECKS=$((CHECKS+1))
  case "$status" in
    OK) printf '  [%s] %s: %s\n' "$(green OK)" "$label" "$detail" ;;
    WARN) WARNINGS=$((WARNINGS+1)); printf '  [%s] %s: %s\n' "$(yellow WARN)" "$label" "$detail" ;;
    FAIL) ISSUES=$((ISSUES+1)); printf '  [%s] %s: %s\n' "$(red FAIL)" "$label" "$detail" ;;
    INFO) printf '  [INFO] %s: %s\n' "$label" "$detail" ;;
    NA) printf '  [N/A] %s: %s\n' "$label" "$detail" ;;
  esac
}
usage() { printf 'Usage: %s [--report FILE] [--help]\n' "$0"; }
REPORT=
while [ "$#" -gt 0 ]; do
  case "$1" in
    --report) [ "$#" -ge 2 ] || { usage >&2; exit 2; }; REPORT=$2; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    *) printf 'Unknown option: %s\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done
if [ -n "$REPORT" ] && [ "\${HEALTH_CHECK_REDIRECTED:-0}" != 1 ]; then
  HEALTH_CHECK_REDIRECTED=1; export HEALTH_CHECK_REDIRECTED
  "$0" >"$REPORT" 2>&1; exit $?
fi
UPTIME=N/A
if [ -r /proc/uptime ]; then
  UPTIME=$(awk '{s=int($1);d=int(s/86400);h=int((s%86400)/3600);m=int((s%3600)/60);if(d)printf "%dd %dh %dm",d,h,m;else if(h)printf "%dh %dm",h,m;else printf "%dm",m}' /proc/uptime 2>/dev/null)
elif have uptime; then UPTIME=$(uptime 2>/dev/null | sed 's/.*up[[:space:]]*//;s/,.*//'); fi
printf '\n'; bold "MACHINE HEALTH CHECK"; printf ' v%s\n' "$VERSION"
printf '%s\n' '------------------------------------------------------------'
printf 'Host: %s | OS: %s | Kernel: %s | Arch: %s | Uptime: %s\n' "$HOST" "$OS" "$KERNEL" "$ARCH" "$UPTIME"

section "SYSTEM"
if [ -r /etc/os-release ]; then
  DIST=$(awk -F= '/^PRETTY_NAME=/ {gsub(/"/,"",$2);print $2;exit}' /etc/os-release)
  record INFO Distribution "\${DIST:-unknown}"
else record NA Distribution "/etc/os-release unavailable"; fi
record INFO Shell "\${SHELL:-unknown}"

section "CPU AND MEMORY"
if [ -r /proc/cpuinfo ]; then
  CPU=$(awk -F: '/model name|Hardware|Processor/ {gsub(/^[ \t]+/,"",$2);print $2;exit}' /proc/cpuinfo)
  CORES=$(grep -c '^processor' /proc/cpuinfo 2>/dev/null || true)
  [ -n "$CPU" ] && record INFO CPU "$CPU" || record NA CPU "Model not exposed"
  [ -n "$CORES" ] && record INFO "Logical CPUs" "$CORES"
else record NA CPU "/proc/cpuinfo unavailable"; fi
if [ -r /proc/meminfo ]; then
  MEM=$(awk '/^MemTotal:/ {t=$2} /^MemAvailable:/ {a=$2} /^MemFree:/ && a=="" {a=$2} END {if(t>0){u=t-a;printf "%.0f MiB used / %.0f MiB total (%.0f%%)",u/1024,t/1024,u*100/t}}' /proc/meminfo 2>/dev/null)
  MP=$(awk '/^MemTotal:/ {t=$2} /^MemAvailable:/ {a=$2} /^MemFree:/ && a=="" {a=$2} END {if(t>0)printf "%d",(t-a)*100/t}' /proc/meminfo 2>/dev/null)
elif have free; then MEM=$(free -m 2>/dev/null | awk '/^Mem:/ {printf "%s MiB used / %s MiB total",$3,$2}'); MP=; else MEM=; MP=; fi
[ -n "$MEM" ] && record INFO Memory "$MEM" || record NA Memory "No supported memory source"
if [ -n "$MP" ]; then
  if [ "$MP" -ge 90 ] 2>/dev/null; then record FAIL "Memory pressure" "$MP% used"
  elif [ "$MP" -ge 80 ] 2>/dev/null; then record WARN "Memory pressure" "$MP% used"
  else record OK "Memory pressure" "$MP% used"; fi
else record NA "Memory pressure" "Usage percentage unavailable"; fi
record NA "CPU temperature" "Not reliably exposed on all supported platforms"

section "STORAGE"
if have df; then
  df -P -k 2>/dev/null | awk 'NR>1 {gsub(/%/,"",$5);printf "  %s: %s%% used (%s KiB available)\n",$6,$5,$4}'
  ROOTP=$(df -P / 2>/dev/null | awk 'NR==2 {gsub(/%/,"",$5);print $5}')
  if [ -n "$ROOTP" ]; then
    if [ "$ROOTP" -ge 95 ] 2>/dev/null; then record FAIL "Root filesystem" "$ROOTP% used"
    elif [ "$ROOTP" -ge 85 ] 2>/dev/null; then record WARN "Root filesystem" "$ROOTP% used"
    else record OK "Root filesystem" "$ROOTP% used"; fi
  else record NA "Root filesystem" "Usage unavailable"; fi
else record NA "Disk usage" "df unavailable"; fi

section "PROCESSES"
if have ps; then ps -eo pid,comm,%cpu,%mem 2>/dev/null | sort -k3,3nr | sed -n '1,6p'; else record NA Processes "ps unavailable"; fi

section "NETWORK"
if have ip; then ip -brief address 2>/dev/null | sed 's/^/  /'
elif have ifconfig; then ifconfig -a 2>/dev/null | awk '/^[^ \t].*:/ {print "  "$1} /inet / {print "    "$2}'
elif [ -r /proc/net/dev ]; then awk 'NR>2 {gsub(/:/,"",$1);print "  "$1}' /proc/net/dev
else record NA "Network interfaces" "No supported inspection method"; fi
if have ping; then
  if ping -c 1 -W 2 1.1.1.1 >/dev/null 2>&1; then record OK "External connectivity" "1.1.1.1 responded"
  else record WARN "External connectivity" "Ping failed or ICMP blocked"; fi
else record NA "External connectivity" "ping unavailable"; fi

section "SERVICES AND SECURITY"
if have rc-status; then record INFO "Service manager" "OpenRC available"
elif have systemctl; then record INFO "Service manager" "systemd available"
elif have service; then record INFO "Service manager" "service command available"
else record NA "Service manager" "Not detected"; fi
if have ss; then N=$(ss -lntu 2>/dev/null | awk 'NR>1{n++}END{print n+0}'); record INFO "Listening sockets" "$N"
elif have netstat; then N=$(netstat -lntu 2>/dev/null | awk 'NR>2{n++}END{print n+0}'); record INFO "Listening sockets" "$N"
else record NA "Listening sockets" "ss/netstat unavailable"; fi
if have who; then N=$(who 2>/dev/null | wc -l | tr -d ' '); record INFO "Logged-in sessions" "$N"
else record NA "Logged-in sessions" "who unavailable"; fi

section "LOGS"
if [ -r /var/log/messages ]; then
  N=$(tail -n 200 /var/log/messages 2>/dev/null | grep -iE 'error|critical|failed|warning' | wc -l | tr -d ' ')
  record INFO "Recent log matches" "$N warning/error-like lines in messages"
elif [ -r /var/log/syslog ]; then
  N=$(tail -n 200 /var/log/syslog 2>/dev/null | grep -iE 'error|critical|failed|warning' | wc -l | tr -d ' ')
  record INFO "Recent log matches" "$N warning/error-like lines in syslog"
else record NA "System logs" "No readable messages/syslog file"; fi

section "OVERALL RESULT"
if [ "$ISSUES" -gt 0 ]; then printf 'Status: %s\n' "$(red CRITICAL)"
elif [ "$WARNINGS" -gt 0 ]; then printf 'Status: %s\n' "$(yellow ATTENTION)"
else printf 'Status: %s\n' "$(green HEALTHY)"; fi
printf 'Checks: %s | Warnings: %s | Failures: %s\n' "$CHECKS" "$WARNINGS" "$ISSUES"
printf 'Note: Read-only heuristic snapshot, not a hardware diagnostic or security audit.\n'
[ "$ISSUES" -eq 0 ] && exit 0
exit 1
