#!/usr/bin/env bash
# Exercises the built dnf repo with a real dnf client over file://, with both
# package and repo-metadata signature checking on.
set -euo pipefail

REPO_ROOT="${1:?usage: test-rpm-repo.sh <repo-root>}"
REPO_ABS=$(cd "$REPO_ROOT" && pwd)
PKG="${2:-kokos}"   # rpm package NAME to install

docker run --rm --platform linux/amd64 -v "$REPO_ABS":/repo:ro fedora:40 bash -c "
set -e
cat > /etc/yum.repos.d/kuksov.repo <<'EOF'
[kuksov]
name=kuksov.dev packages
baseurl=file:///repo/rpm/stable/\$basearch
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=file:///repo/kuksov-archive-keyring.asc
EOF
rpm --import /repo/kuksov-archive-keyring.asc
# Fedora's own repos have to stay enabled. The package really does require
# gtk3, webkit2gtk4.1 and glibc >= 2.39, and with '*' disabled nothing can
# provide them, so the resolve fails before any signature is ever checked.
# This went unnoticed because the test had only ever run against
# make-fixture.sh's rpm, which requires only glibc >= 2.39: the fedora:40 image
# already has that installed, so the resolve passes with '*' disabled. The allowed
# repos are named explicitly rather than dropping the flag, so a third-party
# repo cannot slip into the resolve; 'kokos' is in none of them, so the
# package itself still comes from ours.
dnf -y --disablerepo='*' --enablerepo=kuksov --enablerepo=fedora --enablerepo=updates install $PKG
rpm -q $PKG
rpm -qi $PKG | grep -qi 'Signature.*Key ID' || { echo 'FAIL: rpm is unsigned'; exit 1; }
echo OK-fedora40
"

echo "PASS: rpm repo verified"
