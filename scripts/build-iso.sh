#!/usr/bin/env bash
# Build the llm.asm bare-metal Qwen3-0.6B ISO on Debian or Ubuntu (WSL works).
# llm.asm is by Alexey Fateev (MIT) and contributors. See ../CREDITS.md.
#
# Usage:   bash scripts/build-iso.sh
# Optional environment variables:
#   WORKDIR  where llm.asm is cloned           (default: $HOME/llm.asm)
#   OUTDIR   where the finished ISO is copied  (default: $HOME/ai-metal-out)
#   MODEL    an already exported .asmbin; skips the model download
set -euo pipefail

REPO_URL=https://github.com/alesha-pro/llm.asm
COMMIT=677cd6c            # the llm.asm commit these scripts were tested with
WORKDIR=${WORKDIR:-$HOME/llm.asm}
OUTDIR=${OUTDIR:-$HOME/ai-metal-out}
MODEL=${MODEL:-}
PACKAGES="git make curl binutils nasm python3 python3-numpy grub-common grub-pc-bin grub-efi-amd64-bin mtools xorriso"

die() { echo "error: $*" >&2; exit 1; }

# 1. Tools
missing=()
for tool in git make curl ld objcopy nasm python3 grub-mkrescue mformat xorriso sha256sum; do
    command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
done
python3 -c 'import numpy' >/dev/null 2>&1 || missing+=("python3-numpy")
[[ -d /usr/lib/grub/i386-pc ]] || missing+=("grub-pc-bin")
[[ -d /usr/lib/grub/x86_64-efi ]] || missing+=("grub-efi-amd64-bin")
if (( ${#missing[@]} )); then
    echo "Missing: ${missing[*]}" >&2
    echo "Install the build tools, then run this script again:" >&2
    echo "  sudo apt update && sudo apt install $PACKAGES" >&2
    exit 1
fi

# 2. Source, pinned to the tested commit
if [[ ! -e "$WORKDIR" ]]; then
    git clone --config core.autocrlf=false "$REPO_URL" "$WORKDIR"
    git -C "$WORKDIR" checkout --quiet --detach "$COMMIT"
fi
head=$(git -C "$WORKDIR" rev-parse HEAD) || die "$WORKDIR is not a git checkout"
[[ $head == "$COMMIT"* ]] || die "$WORKDIR is at ${head:0:7}, expected $COMMIT. Set WORKDIR to a new folder."
git -C "$WORKDIR" diff --quiet HEAD || die "$WORKDIR has local changes. Set WORKDIR to a new folder."

# 3. Model weights
if [[ -n $MODEL ]]; then
    [[ -f $MODEL ]] || die "MODEL not found: $MODEL"
    MODEL=$(realpath "$MODEL")
else
    MODEL="$WORKDIR/models/qwen3-0.6b-q8_0.asmbin"
    if [[ ! -f $MODEL ]]; then
        # ci_fetch_model.sh deletes this folder when it finishes.
        [[ ! -e "$WORKDIR/models/qwen3-0.6b-bf16" ]] ||
            die "$WORKDIR/models/qwen3-0.6b-bf16 already exists and the download step would delete it. Move it first."
        echo "Downloading Qwen/Qwen3-0.6B from huggingface.co (pinned revision, hash checked)..."
        bash "$WORKDIR/scripts/ci_fetch_model.sh" 0.6b
    fi
fi
[[ $(head -c 4 "$MODEL") == ASML ]] || die "$MODEL is not an .asmbin file"

# 4. Build. mkiso.sh can fall back to a UEFI-only image, so check the result.
make -C "$WORKDIR" os-iso FAST_Q8=1 MODEL="$MODEL"
iso="$WORKDIR/build/asm-llm-os.iso"
records=$(xorriso -indev "$iso" -report_el_torito plain 2>/dev/null)
for platform in BIOS UEFI; do
    grep -Eq "El Torito boot img :.* $platform " <<<"$records" ||
        die "the ISO has no $platform boot record. Check grub-pc-bin and grub-efi-amd64-bin."
done

# 5. Output
mkdir -p "$OUTDIR"
cp "$iso" "$OUTDIR/asm-llm-os.iso"
(cd "$OUTDIR" && sha256sum asm-llm-os.iso | tee SHA256SUMS)
echo
echo "Done: $OUTDIR/asm-llm-os.iso (BIOS + UEFI boot records present)"
