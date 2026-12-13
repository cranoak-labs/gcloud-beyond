#!/bin/bash
set -euo pipefail

sshd_config=/etc/ssh/sshd_config
if grep -Eq '^[[:space:]]*AllowUsers[[:space:]]+' "$sshd_config"; then
  if ! awk -v user="${ssh_user}" '$1 == "AllowUsers" { for (i = 2; i <= NF; i++) if ($i == user) allowed = 1 } END { exit !allowed }' "$sshd_config"; then
    sed -i -E "/^[[:space:]]*AllowUsers[[:space:]]/ s/$/ ${ssh_user}/" "$sshd_config"
    /usr/sbin/sshd -t
    systemctl reload sshd
  fi
fi

# Install K3s SELinux/networking prerequisites and OpenSCAP scanner
dnf install -y \
  container-selinux \
  selinux-policy-base \
  iptables \
  openscap-scanner \
  scap-security-guide

# Ensure SSH user home directory exists before appending .bashrc defaults
# (On GCP, google-guest-agent creates the user home dir on boot or first login)
bashrc_snippet='
set -o vi
alias cl="clear"'

for bashrc_home in /root "/home/${ssh_user}"; do
  if [ "$bashrc_home" != "/root" ] && [ ! -d "$bashrc_home" ]; then
    mkdir -p "$bashrc_home"
    chown "${ssh_user}:${ssh_user}" "$bashrc_home" 2>/dev/null || true
  fi

  bashrc_file="$bashrc_home/.bashrc"
  if [ -d "$bashrc_home" ] && ! grep -qF 'alias cl="clear"' "$bashrc_file" 2>/dev/null; then
    printf '%s\n' "$bashrc_snippet" >> "$bashrc_file"
  fi
done

cat > /usr/local/sbin/openscap-first-scan <<'OPENSCAP_SCAN_SCRIPT'
${openscap_scan_script}
OPENSCAP_SCAN_SCRIPT
chmod 0755 /usr/local/sbin/openscap-first-scan
/usr/local/sbin/openscap-first-scan