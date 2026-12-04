# CloudByte Solutions: Linux SysAdmin Project

A multi-user Linux server for a fictional 12-person startup, built on a local
Amazon Linux 2023 VM and then redeployed to AWS EC2. Bash scripts and cron
handle the routine admin work.

- **Access control:** 12 users in 4 groups, with team folders protected by
  setgid and a shared dropbox protected by the sticky bit
- **User onboarding:** one script creates accounts interactively or from a CSV,
  with a dry-run mode
- **Backups:** nightly archives of `/shared`, with weekly cleanup of old ones
- **Monitoring:** hourly log analysis, plus health reports every two hours that
  flag high disk usage, zombie processes and stopped services
- **Testing:** 7 verification scripts that check the setup and report pass or fail

**Built with:** Bash, cron, Amazon Linux 2023, AWS EC2, Vagrant

## Project Structure

```text
linux-project/
├── data/
│   ├── cloudbyte-users.csv         # The 12 CloudByte staff accounts
│   └── new-hires.csv               # Sample users for testing onboarding
├── docs/
│   ├── differences-log.txt         # Local VM vs EC2 differences
│   ├── permissions-test-report.md  # Permission tests: expected vs observed
│   ├── server-handbook.md          # Server reference guide
│   └── server-setup-log.txt        # Record of the initial server setup
├── scripts/
│   ├── analyse-logs.sh             # Summarises the app log into a report
│   ├── backup-shared.sh            # Archives /shared to a dated .tar.gz
│   ├── clean-backups.sh            # Deletes backups older than 7 days
│   ├── log-generator.sh            # Generates a synthetic app log
│   ├── onboard-user.sh             # Creates users interactively or from a CSV
│   └── system-health.sh            # Reports server health and raises alerts
├── verify-scripts/                 # Pass/fail checks
│   ├── verify-backup.sh            # Backup scripts, archives and cron jobs
│   ├── verify-ec2.sh               # Full EC2 deployment
│   ├── verify-foundations.sh       # Groups, users and directories
│   ├── verify-health.sh            # Health reports and cron job
│   ├── verify-logs.sh              # Log generation, analysis and cron job
│   ├── verify-onboarding.sh        # Onboarding script and sample CSV
│   └── verify-permissions.sh       # Team folders, setgid and dropbox
├── README.md                       # Project overview
└── Vagrantfile                     # Local VM configuration
```

## Users and shared storage

Each team has a private folder that only its members can open. Kate and Leo
are also in `admins`, which manages the company docs, reports and dropbox.

| Group | Members |
|---|---|
| `engineering` | alice, bob, carol, dave |
| `marketing` | emma, frank, grace |
| `operations` | henry, iris, jack, kate, leo |
| `admins` | kate, leo |

| Path | Group | Mode | Effect |
|---|---|---|---|
| `/shared/<team>` | the team | `2770` | Team only; new files inherit the team's group |
| `/shared/dropbox` | `admins` | `1773` | Staff can submit files, but not list the folder or delete each other's |
| `/shared/company-docs` | `admins` | `775` | Everyone reads, admins write |
| `/shared/backups` | `admins` | `2770` | Admins only |
| `/logs/reports` | `admins` | `775` | Everyone reads, admins write |

I tested these rules as different users and recorded the results in the
[permissions report](docs/permissions-test-report.md). It also documents one
gap: a user who knows a dropbox file's exact name can still read it.

## User onboarding

`onboard-user.sh` creates an account, adds it to a team and forces a password
change at first login. It prompts for one user or reads a whole CSV:

```bash
sudo bash scripts/onboard-user.sh --csv data/new-hires.csv --dry-run
```

Existing users are skipped, so the same CSV can be run again safely. A row with
an unknown group is reported without stopping the rest.

## Backups

`backup-shared.sh` archives `/shared` every night at 02:00. If a run fails or is
interrupted, it removes the incomplete archive so it can't be mistaken for a
good backup. `clean-backups.sh` runs on Sundays and deletes archives older than
7 days; `--preview` lists them without deleting anything.

## Log analysis

`analyse-logs.sh` runs hourly and reports the number of entries per severity,
the busiest hour and every critical error. The server has no real application,
so `log-generator.sh` creates the log data to analyse.

## Health monitoring

`system-health.sh` runs every two hours and records load, memory, disk, top
processes, services and logged-in users. It adds an alert to the report if disk
usage passes 80%, a zombie process appears, or `crond` or `sshd` is down.
Reports older than a week are archived.

## Moving to AWS EC2

I rebuilt the server on a `t3.micro` instance, including all the users, groups
and shared folders. The move changed a few things:

- **Files:** there is no shared folder as on the VM, so I copied them with `scp`
- **Cron:** jobs needed new absolute paths under `/home/ec2-user`
- **Time zone:** EC2 uses UTC, so the 02:00 backup no longer runs at 02:00 local time

The full comparison is in the [differences log](docs/differences-log.txt).

## Verification

Each script in `verify-scripts/` prints a pass or fail for every check:

```bash
# On the local VM
bash /vagrant/verify-scripts/verify-permissions.sh

# On EC2, from the project folder
bash verify-scripts/verify-ec2.sh
```
