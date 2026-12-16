# Day 75: Interview Mode — Linux Troubleshooting & Incident Postmortems

## Objective
Transitioned into **Interview Mode** (65% interview preparation, 35% hands-on drills) by practising a calm, structured 60-second Linux triage workflow covering CPU load, memory/OOM checks, disk space, inode exhaustion, and listening ports, followed by writing a blameless incident postmortem and converting it into a 2-minute STAR interview story.

---

## 1. Local Linux 60-Second Triage & Port-Conflict Drill

Executed diagnostic commands locally on Ubuntu (WSL2) to build muscle memory for live production troubleshooting:

* **Load Average & CPU Cores:** Checked `uptime` and `nproc` to compare 1m, 5m, and 15m load averages against available CPU cores.
* **Memory & OOM Killer:** Verified free/available RAM and swap using `free -h`, and inspected kernel logs via `dmesg -T | grep -i -E "oom|killed process"`.
* **Disk Space & Inodes:** Audited block storage with `df -h` and inode consumption with `df -i`.
* **Top Resource Processes:** Identified top CPU and memory consumers via `ps aux --sort=-%cpu | head -n 6` and `ps aux --sort=-%mem | head -n 6`.
* **Port Conflict Simulation:** Started a temporary HTTP listener on port `8089` (`python3 -m http.server 8089`), located its PID using `ss -tulnp | grep 8089`, and terminated it gracefully using `kill -TERM <PID>` instead of `kill -9`.

---

## 2. Terminal Outputs & Evidence

### A. Linux 60-Second Triage — Part 1 (Load, Memory & Disk Space)
![Linux Triage Part 1](screenshots/01-linux-triage-part1.png)

### B. Linux 60-Second Triage — Part 2 (Inodes, Top Processes & Listening Ports)
![Linux Triage Part 2](screenshots/02-linux-triage-part2.png)

### C. Port Conflict Simulation (`ss` & `kill -TERM`)
![Port Conflict Drill](screenshots/03-port-conflict-drill.png)

---

## 3. Blameless Incident Postmortem
A complete 5-section blameless incident postmortem covering a simulated production inode-exhaustion outage (Summary & Impact, Timeline, Root Cause, What Went Well / What Went Wrong, and Action Items) is documented in [`postmortem.md`](./postmortem.md).

---

## 4. Two-Minute STAR Interview Story

* **Situation:** During peak hours, a production web server began returning HTTP 500 errors, blocking ~30% of users from uploading files or logging in.
* **Task:** As the on-call engineer, I needed to diagnose the root cause without rebooting the server and restore service availability quickly.
* **Action:** I followed a structured 60-second Linux triage (`uptime`, `free -h`, `df -h`, `df -i`). While `df -h` showed 45% free disk space, `df -i` revealed 100% inode exhaustion on `/var` caused by millions of uncleaned temporary session files. I safely purged orphaned session files in batches and restarted the application service (`systemctl restart app.service`).
* **Result:** Full service was restored within 25 minutes. To prevent recurrence, I added a daily automated cleanup timer for files older than 24 hours and configured an Alertmanager rule to alert at 80% inode usage.

---

## 5. Key Troubleshooting Concepts (Submission Checklist)

### Q1. Why can a Linux server report *"No space left on device"* even when `df -h` shows 40% free disk space?
1. **Inode Exhaustion (`df -i` = 100%):** Every file in a Linux filesystem requires an inode to store metadata (permissions, ownership, block pointers). If an application generates millions of tiny files, all available inodes are consumed even when gigabytes of block storage remain free.
2. **Deleted-but-Open Files (`lsof +L1`):** A running process still holds an open file descriptor to a large deleted file, preventing the kernel from reclaiming those disk blocks.

### Q2. What happens when a large log file is deleted with `rm` while a process still holds an open file descriptor to it?
* Running `rm` only unlinks the filename from the directory structure. Because the running process still holds an open **File Descriptor (FD)**, the Linux kernel keeps the underlying data blocks allocated on disk, so `df -h` continues to show the disk as full.
* **Fix:** Either restart/reload the service holding the file open so it releases the FD, or truncate the file in place (`truncate -s 0 /path/to/logfile`) instead of using `rm`.

---

## 6. Linux Troubleshooting Quick-Reference Playbook

| Symptom | First Commands to Run | Common Root Causes |
| :--- | :--- | :--- |
| **High Load / Slow Server** | `uptime`, `top`/`htop`, `vmstat 1`, `iostat -xz 1` | Runaway CPU process, heavy disk I/O wait, or memory swapping |
| **"No space left on device"** | `df -h`, `df -i`, `du -sh /*`, `lsof +L1` | Unrotated logs, 100% inode usage, or deleted-but-open files |
| **Service Won't Start** | `systemctl status <svc>`, `journalctl -u <svc> -n 50` | Port already in use, invalid config syntax, or wrong permissions |
| **Process Killed Suddenly** | `dmesg -T \| grep -i oom`, `free -h` | Linux OOM Killer terminated the process due to memory exhaustion |

---

## 7. Cleanup & Safety Verification
* Verified that the temporary `python3 -m http.server 8089` listener was gracefully terminated via `kill -TERM` and port `8089` is completely free.
* Zero AWS or cloud resources were provisioned during this lab.
