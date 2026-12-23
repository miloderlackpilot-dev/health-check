# Machine Health Check

A read-only, POSIX `/bin/sh` health monitor for Linux, Alpine Linux and iSH on iOS.

## Checks
- Hostname, OS, kernel, architecture and uptime
- CPU model and logical CPU count when exposed
- RAM usage and pressure thresholds
- Filesystem usage and root filesystem thresholds
- Top processes by CPU usage
- Network interfaces and basic external connectivity
- Service-manager detection, listening sockets and logged-in sessions where available
- Basic scan of readable system log files
- Overall status: **HEALTHY**, **ATTENTION** or **CRITICAL**

## Run

```sh
chmod +x health-check.sh
./health-check.sh
```

On iSH, use `sh health-check.sh` if executable permissions are inconvenient.

Save console output to a text report:

```sh
./health-check.sh --report health-report.txt
```

Help: `./health-check.sh --help`

## iSH limitations
iSH runs a Linux userland inside the iOS app sandbox. Host hardware sensors, real CPU temperature, full host process data, all network interfaces, service managers and system logs may not be exposed. The script reports unavailable data as N/A rather than inventing values.

## Status thresholds
- **CRITICAL**: RAM usage at least 90%, or root filesystem usage at least 95%.
- **ATTENTION**: RAM usage at least 80%, root filesystem usage at least 85%, or a failed ping probe.
- **HEALTHY**: no warning or critical condition detected.

A failed ping may mean ICMP is blocked, not that internet access is unavailable.

## Exit codes
- `0`: no critical threshold detected
- `1`: one or more critical thresholds detected
- `2`: invalid command-line arguments

The script does not install packages, change settings, restart services or modify system files. The optional report file is the only requested write operation.
