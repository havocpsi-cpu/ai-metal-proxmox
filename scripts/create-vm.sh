#!/usr/bin/env bash
# Create a diskless Proxmox VE VM that boots the llm.asm ISO.
# Run as root on the Proxmox node that will host the VM.
#
# Usage: bash create-vm.sh [options]
#   --vmid N        VM ID (default: next free ID in the cluster)
#   --name NAME     VM name (default: asm-llm-os)
#   --cores N       vCPUs, 1-32 (default: 2)
#   --memory MiB    RAM, 2048-4096 (default: 2048)
#   --iso VOLUME    ISO volume (default: local:iso/asm-llm-os.iso)
#   --start         start the VM after creating it
#   --dry-run       run the checks and print the command, changing nothing
set -euo pipefail

vmid="" name=asm-llm-os cores=2 memory=2048 iso=local:iso/asm-llm-os.iso start=0 dry=0

die() { echo "error: $*" >&2; exit 1; }
usage() { sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//'; }

while (( $# )); do
    case $1 in
        --vmid|--name|--cores|--memory|--iso)
            (( $# >= 2 )) || die "$1 needs a value"
            declare "${1#--}=$2"; shift 2 ;;
        --start) start=1; shift ;;
        --dry-run) dry=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) die "unknown option: $1" ;;
    esac
done

[[ $cores =~ ^[1-9][0-9]*$ ]] && (( cores <= 32 )) || die "--cores must be 1-32"
[[ $memory =~ ^[1-9][0-9]*$ ]] && (( memory >= 2048 && memory <= 4096 )) || die "--memory must be 2048-4096"
[[ -z $vmid || $vmid =~ ^[1-9][0-9]{2,8}$ ]] || die "--vmid must be a number, 100 or higher"

command -v qm >/dev/null && command -v pvesh >/dev/null || die "run this on a Proxmox VE node"
(( EUID == 0 )) || die "run this as root"

# The OS stops at boot without these CPU features, and --cpu host cannot add them.
for flag in avx2 fma f16c; do
    grep -qw "$flag" /proc/cpuinfo || die "this node's CPU lacks $flag, so the OS cannot run here"
done

threads=$(nproc)
(( cores <= threads )) || die "--cores $cores is more than this node's $threads threads"
(( cores < threads )) || echo "warning: the VM keeps its cores busy even when idle; this gives it every thread" >&2

available=$(awk '/^MemAvailable:/ { print int($2 / 1024) }' /proc/meminfo)
(( available >= memory )) || echo "warning: only $available MiB of memory is available" >&2

path=$(pvesm path "$iso") || die "cannot resolve $iso"
[[ -f $path ]] || die "ISO not found at $path. Upload it first."

if [[ -z $vmid ]]; then
    vmid=$(pvesh get /cluster/nextid)
else
    pvesh get /cluster/nextid --vmid "$vmid" >/dev/null 2>&1 || die "VM ID $vmid is already in use"
fi

cmd=(qm create "$vmid" --name "$name" --machine q35 --bios seabios --cpu host
     --cores "$cores" --memory "$memory" --balloon 0 --vga std --serial0 socket
     --ide2 "$iso,media=cdrom" --boot order=ide2)

if (( dry )); then
    printf 'Checks passed. Would run:\n '; printf ' %q' "${cmd[@]}"; printf '\n'
    (( ! start )) || echo "  qm start $vmid"
    exit 0
fi

"${cmd[@]}"
echo "Created VM $vmid ($name)."
if (( start )); then
    qm start "$vmid"
    echo "Started. Open the VM's Console, or run: qm terminal $vmid"
else
    echo "Start it with: qm start $vmid"
fi
echo "Stop it when not in use (it stays busy while idle): qm stop $vmid"
