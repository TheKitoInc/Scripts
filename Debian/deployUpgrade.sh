#!/usr/bin/env bash

set -Eeuo pipefail

# ------------------------------------------------------------------------------
# ROOT CHECK
# ------------------------------------------------------------------------------

if [[ "${EUID}" -ne 0 ]]; then
    echo "ERROR: Please run this script as root."
    exit 1
fi

# ------------------------------------------------------------------------------
# APT CONFIGURATION
# ------------------------------------------------------------------------------

export DEBIAN_FRONTEND=noninteractive

echo "=== Configuring APT repositories ==="

mkdir -p /etc/apt/sources.list.d

rm -f /etc/apt/sources.list

find /etc/apt/sources.list.d -type f \( -name '*.sources' -o -name '*.list' \) -delete

cat > /etc/apt/sources.list.d/debian.sources <<'EOF'
Types: deb deb-src
URIs: https://deb.debian.org/debian
Suites: stable stable-updates
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg

Types: deb deb-src
URIs: https://security.debian.org/debian-security
Suites: stable-security
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg
EOF

# ------------------------------------------------------------------------------
# UPDATE
# ------------------------------------------------------------------------------

echo "=== Updating package lists ==="

apt-get update

# ------------------------------------------------------------------------------
# UPGRADE
# ------------------------------------------------------------------------------

echo "=== Performing upgrade ==="

apt-get upgrade -y

echo "=== Performing distribution upgrade ==="

apt-get dist-upgrade -y


# ------------------------------------------------------------------------------
# CLEANUP
# ------------------------------------------------------------------------------

echo "=== Removing unused packages ==="

apt-get autoremove -y

echo "=== Cleaning package cache ==="

apt-get autoclean -y

echo
echo "=== System upgrade completed ==="
echo

# ------------------------------------------------------------------------------
# REBOOT CHECK
# ------------------------------------------------------------------------------

if [[ -f /var/run/reboot-required ]]; then
    echo "WARNING: System upgrade completed, will reboot now to apply changes."
    sleep 5
    reboot 
else
    echo "=== No reboot required ==="
fi

exit 0
