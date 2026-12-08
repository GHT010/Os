#!/bin/bash
# One-command build:   sudo ./build.sh            (on Debian 12 / Debian-based host)
#                      ./build.sh --docker        (any Linux with Docker; no root needed on host)
# Output: ./win7like-debian12-amd64.iso
set -euo pipefail

cd "$(dirname "$(readlink -f "$0")")"
OUT="win7like-debian12-amd64.iso"

run_inner() {
	export DEBIAN_FRONTEND=noninteractive
	if ! command -v lb >/dev/null 2>&1 || ! command -v xorriso >/dev/null 2>&1; then
		apt-get update
		apt-get install -y live-build debootstrap xorriso squashfs-tools syslinux syslinux-common \
			isolinux dosfstools mtools git ca-certificates
	fi
	if [ -r /etc/os-release ]; then
		# shellcheck disable=SC1091
		. /etc/os-release
		if [ "${ID:-}" = "ubuntu" ]; then
			echo "ERROR: Ubuntu ships an old, incompatible live-build. Use './build.sh --docker' or a Debian 12 host." >&2
			exit 1
		fi
	fi
	lb clean --purge >/dev/null 2>&1 || true
	lb config
	lb build
	iso="$(find . -maxdepth 1 -name '*.iso' | head -n1)"
	if [ -z "$iso" ]; then
		echo "ERROR: build finished but no .iso was produced. See build.log." >&2
		exit 1
	fi
	mv -f "$iso" "$OUT"
	sha256sum "$OUT" > "$OUT.sha256"
	echo "SUCCESS: $(pwd)/$OUT"
}

case "${1:-}" in
--inner)
	run_inner
	if [ -n "${HOST_UID:-}" ]; then chown "$HOST_UID:${HOST_GID:-$HOST_UID}" "$OUT" "$OUT.sha256" 2>/dev/null || true; fi
	;;
--docker)
	command -v docker >/dev/null || { echo "docker not found" >&2; exit 1; }
	docker run --rm --privileged -e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)" \
		-v "$PWD":/work -w /work debian:bookworm bash ./build.sh --inner
	;;
"")
	if [ "$(id -u)" -ne 0 ]; then
		echo "Run as root:  sudo ./build.sh   (or: ./build.sh --docker)" >&2
		exit 1
	fi
	run_inner
	;;
*)
	echo "usage: $0 [--docker]" >&2
	exit 2
	;;
esac
