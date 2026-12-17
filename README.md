# Linux Fundamentals — AWS portfolio starter

This project is a four-page portfolio served by nginx in Docker on Ubuntu EC2. Bash scripts automate deployment, health monitoring and backups. Replace all placeholders with your own public portfolio information before submission; this starter is not deployment evidence.

## 1. EC2 and SSH (local computer)

In the EC2 console, select Ubuntu Server 24.04 LTS (or another supported LTS), a free-tier-eligible instance and storage option confirmed for your AWS account, a key pair, and an assigned public IPv4 address. Set inbound security-group rules to SSH TCP 22 from **My IP** and HTTP TCP 80 from anywhere IPv4 (0.0.0.0/0). Do not add unnecessary inbound rules. Verify costs and free-tier limits before launch. Stop when not needed and terminate after the viva after saving evidence.

From a Linux terminal (or WSL with the key in its Linux home folder), use the actual key path and IP:

    chmod 400 ~/portfolio-key.pem
    ls -l ~/portfolio-key.pem
    ssh -i ~/portfolio-key.pem ubuntu@PUBLIC_IP

Never upload the key to GitHub, the website, a chat, or the EC2 server. If using Windows without WSL, Windows ACLs require different commands; ask for help rather than changing permissions blindly.

## 2. Install tools and deploy

On EC2 as the normal ubuntu user:

    sudo apt update
    sudo apt upgrade -y
    sudo apt install -y docker.io git curl cron ufw unattended-upgrades lynis
    sudo systemctl enable --now docker cron
    sudo usermod -aG docker "$USER"

Log out and reconnect using SSH to refresh group membership. Docker group access is effectively root-equivalent; only grant it to trusted users.

    groups
    docker version

Copy the personalized repository to this machine, e.g. clone your own public GitHub repository (or use SCP from your local computer), then enter it.

    cd ~/linux-fundamentals-project-70182507
    chmod 750 scripts/*.sh
    ./scripts/deploy.sh 1.0
    docker images
    docker ps
    curl -I http://localhost/
    curl http://localhost/health.txt

The website must also load from a different device at http://PUBLIC_IP/. The one intended publicly exposed container port is HTTP TCP 80. The health endpoint should return OK with HTTP 200.

Manual equivalent of the initial container deployment, for explanation in your viva:

    docker build -t mysite:1.0 .
    docker run -d --name portfolio --restart unless-stopped -p 80:80 mysite:1.0

Use these manual commands only if no conflicting container is running; otherwise use deploy.sh.

## 3. Hardening — do not automate blindly

Keep a working SSH connection open and verify a second key-based connection before SSH or firewall changes. On any unexpected result stop and investigate before continuing.

### Updates

    apt list --upgradable
    sudo dpkg-reconfigure -plow unattended-upgrades
    cat /etc/apt/apt.conf.d/20auto-upgrades
    systemctl status apt-daily-upgrade.timer --no-pager

Enable automatic updates in the prompt.

### SSH

In the first session, back up the configuration:

    sudo cp -a /etc/ssh/sshd_config /etc/ssh/sshd_config.portfolio-backup
    sudo nano /etc/ssh/sshd_config.d/00-portfolio.conf

Enter:

    PermitRootLogin no
    PasswordAuthentication no
    KbdInteractiveAuthentication no
    PubkeyAuthentication yes

Verify syntax and effective values **before** reloading. If these checks do not match the intended values, do not reload; review earlier SSH configuration directives or snippets.

    sudo sshd -t
    sudo sshd -T | grep -E 'permitrootlogin|passwordauthentication|kbdinteractiveauthentication|pubkeyauthentication'

Expected values are no, no, no and yes respectively. Only then reload:

    sudo systemctl reload ssh

Test a new key login from the local computer. Do not close your original working session until successful. If a check fails, leave the existing session open and fix the snippet before attempting another reload.

### Firewall

Allow SSH **before** enabling UFW. The AWS security group separately restricts SSH to your IP.

    sudo ufw default deny incoming
    sudo ufw default allow outgoing
    sudo ufw allow 22/tcp
    sudo ufw allow 80/tcp
    sudo ufw enable
    sudo ufw status verbose

Verify a fresh SSH connection and the HTTP website again.

### Listening ports and running services

    sudo ss -tulpn
    docker ps
    systemctl list-units --type=service --state=running

Docker-published ports may bypass UFW, so keep only 80:80 published and enforce outside access with the AWS security group. Local-only sockets are not public listeners.

Capture the running service list before changes. Inspect actual installed packages and services, and identify something genuinely unnecessary on YOUR server. If e.g. telnet is installed and unused, inspect removal first with sudo apt -s remove telnet and remove only if safe. If an unused printing service such as cups is actually installed/running and the project needs no printing, sudo systemctl disable --now cups is a possible change. Do not disable SSH, networking, Docker, cron, cloud-init or unknown services. If examples are absent, choose from the actual inventory with instructor guidance. Capture the after list and record the real change and reason.

### Login monitoring

    sudo journalctl -u ssh --since "7 days ago" --no-pager | grep -E 'Failed password|Invalid user|Failed publickey'
    sudo journalctl -u ssh --since "7 days ago" --no-pager | grep -E 'Failed password|Invalid user|Failed publickey' | awk '{for (i=1;i<NF;i++) if ($i=="from"){print $(i+1); break}}' | sort | uniq -c | sort -nr

No matching lines means none found in this log period, not proof of no attempts. Redact personal IP addresses in public evidence as appropriate.

### Least privilege

    ls -l scripts/
    cat .gitignore
    cat .dockerignore

Show key permission on your local machine, not the key contents. Do not commit any credentials, including tokens or secrets in HTML.

### Lynis

    sudo lynis audit system

Record the hardening index and the actual suggestions on your server. Inspect the report and apply at least one relevant, safe suggestion; choose it from the real output rather than claiming a predetermined audit result. Take evidence of the change.

## 4. Scripts, exit codes and cron

    ./scripts/deploy.sh 1.1
    ./scripts/healthcheck.sh
    echo $?
    ./scripts/backup.sh
    echo $?
    ls -l ~/backups
    cat ~/portfolio-logs/healthcheck.log

To demonstrate a failed health check, only temporarily stop your portfolio container:

    docker stop portfolio
    ./scripts/healthcheck.sh
    echo $?
    docker start portfolio
    ./scripts/healthcheck.sh
    echo $?

Expected failed and successful statuses: 1 and 0. Restore the website immediately after the demonstration.

For backup retention, run the backup script four times, then verify that only three timestamped site archives remain in ~/backups. List the contents of an archive using tar -tzf and its filename.

Prepare the log directory, then edit the normal user's crontab:

    mkdir -p ~/portfolio-logs
    chmod 700 ~/portfolio-logs
    crontab -e

Replace 70182507 with the actual repository folder in these two cron lines:

    */5 * * * * /home/ubuntu/linux-fundamentals-project-70182507/scripts/healthcheck.sh >> /home/ubuntu/portfolio-logs/cron-health.log 2>&1
    0 2 * * * /home/ubuntu/linux-fundamentals-project-70182507/scripts/backup.sh >> /home/ubuntu/portfolio-logs/cron-backup.log 2>&1

The backup job runs at 02:00 in the server's configured timezone; check it with timedatectl. Check:

    crontab -l
    sudo systemctl status cron --no-pager
    ls -l ~/portfolio-logs
    tail ~/portfolio-logs/healthcheck.log

Wait at least five minutes for a scheduled health check. Run the backup script manually for immediate evidence and retain genuine nightly cron evidence when it runs.

## 5. Git and submission

Repository: linux-fundamentals-project-70182507. Configure Git with your own name and appropriate email. Add logical groups of files in five meaningful commits on the actual days you work; do not fabricate commit dates.

Example commit messages:
- Add portfolio home and navigation
- Complete about, project and contact pages
- Add Docker packaging and ignore rules
- Add deployment, health check and backup scripts
- Document EC2 configuration and test evidence

    git status
    git log --oneline
    git ls-files

Before pushing, verify no secrets, personal home address, phone number or private key is tracked. Share the repository with your instructor.

## Evidence checklist — capture only real results

- R1: Instance details, security-group inbound rules, working SSH session, key permissions.
- R2: Build output, docker images, docker ps, curl -I, website opened from another device.
- R3: Successful runs of all scripts, failed health status and exit code, crontab and logs, backup listing.
- R4: All eight hardening checks: updates, SSH effective settings, UFW, ports, before/after services, login pipeline, least privilege, Lynis audit and real applied suggestion.
- R5: Git log and status, ignore files, repository link.
- Report: 4–6 pages including introduction, R1–R3 evidence, every hardening item, actual problems and solutions, conclusion.

Store sanitized screenshots in evidence/. Submit 70182507_project_report.pdf and your repository link and live public IP. Do not claim a screenshot, audit result, or deployment exists until you perform it.

## References

- AWS EC2: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/LaunchingAndUsingInstances.html
- Ubuntu SSH: https://ubuntu.com/server/docs/service-openssh/
- Docker networking/firewall: https://docs.docker.com/engine/network/packet-filtering-firewalls/
