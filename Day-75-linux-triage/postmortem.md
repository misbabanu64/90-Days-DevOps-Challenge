# Blameless Incident Postmortem: Application Outage Due to Inode Exhaustion

## 1. Summary & Impact
* **What failed:** Production web application stopped accepting new file uploads and failed to write user session logs, returning HTTP 500 errors.
* **Who was affected:** Approximately 30% of active users trying to log in or upload files.
* **Duration:** 25 minutes (10:15 AM – 10:40 AM IST).

## 2. Timeline
* **10:15 AM:** Monitoring alert fired for elevated HTTP 5xx error rates.
* **10:18 AM:** On-call engineer logged in and executed the 60-second Linux triage (`uptime`, `free -h`, `df -h`, `df -i`).
* **10:21 AM:** `df -h` showed 45% free disk space, but `df -i` revealed `/var` was at 100% inode usage due to millions of tiny uncleaned temporary session files.
* **10:28 AM:** Identified orphaned session files in `/var/tmp/sessions/` and safely removed old files in batches.
* **10:35 AM:** Restarted the application service cleanly (`systemctl restart app.service`) and verified health checks.
* **10:40 AM:** HTTP 5xx error rate dropped to 0%; incident marked resolved.

## 3. Root Cause
The application created a small temporary file per user session in `/var/tmp/sessions/`, and no automated cleanup job or log rotation policy existed for that directory. Over several weeks, millions of small files consumed all available inodes on the filesystem even though gigabytes of disk space remained free.

## 4. What Went Well / What Went Wrong
* **What Went Well:** Fast diagnostic triage using `df -i` pinpointed inode exhaustion within 6 minutes without rebooting the server.
* **What Went Wrong:** Alerting only monitored disk block usage (`df -h > 85%`) and lacked monitoring for inode exhaustion (`df -i`).

## 5. Action Items
* **Configure a daily `systemd` cleanup timer** to delete session files older than 24 hours — *Owner: Platform Engineering*.
* **Add an Alertmanager rule** to trigger a warning when inode usage crosses 80% — *Owner: Observability Team*.
* **Update the Linux Troubleshooting Runbook** to check `df -i` immediately after `df -h` — *Owner: On-Call Lead*.
