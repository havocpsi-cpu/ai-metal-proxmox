# Ai Metal: llm.asm on Proxmox VE

Boot a small AI model straight from an ISO in a Proxmox VM, with no guest operating system such as Linux and no virtual disk.

This repository holds **install instructions and helper scripts only**. The OS itself is [llm.asm](https://github.com/alesha-pro/llm.asm) by Alexey Fateev and contributors, and the model is [Qwen3-0.6B](https://huggingface.co/Qwen/Qwen3-0.6B) by the Qwen Team. See [CREDITS.md](CREDITS.md).

> **Notice**
> - **I did not create this at all.** The OS, the model and the other software are the work of their authors.
> - **Missed a credit?** If we have missed any credits, please let us know by [opening an issue](https://github.com/havocpsi-cpu/ai-metal-proxmox/issues).
> - **No responsibility:** I take no responsibility for any issues or problems. Use anything here, including the ISO, at your own risk.

## Requirements

**Proxmox node**
- A CPU with **AVX2, FMA and F16C**. Check in the node's shell; all three names should print:
  ```bash
  grep -m1 '^flags' /proc/cpuinfo | grep -owE 'avx2|fma|f16c' | sort -u
  ```
  Many low-power chips lack them (for example, the Celeron N3160). Setting the VM CPU type to `host` cannot add missing features.
- 2 GiB of memory for the VM, and about 630 MiB of ISO storage.

**Build machine:** Debian or Ubuntu on x86-64 (a VM or WSL is fine), an internet connection, and a few GB of free disk space. Tested on Ubuntu 26.04.1 in WSL.

## 1. Install the build tools

```bash
sudo apt update
sudo apt install git make curl binutils nasm python3 python3-numpy grub-common grub-pc-bin grub-efi-amd64-bin mtools xorriso
```

## 2. Build the ISO

From this repository's folder, inside Linux:

```bash
bash scripts/build-iso.sh
```

The script:
1. Clones llm.asm into `~/llm.asm` at the tested commit, `677cd6c`.
2. Downloads Qwen3-0.6B (about 1.5 GB) using llm.asm's `ci_fetch_model.sh`, which pins the model revision, checks file hashes, converts the model, and then **deletes its download folder**, `models/qwen3-0.6b-bf16`.
3. Builds the ISO and checks that it has both BIOS and UEFI boot records.
4. Writes `asm-llm-os.iso` and `SHA256SUMS` to `~/ai-metal-out/`.

To use different folders or a model you already converted, set `WORKDIR`, `OUTDIR` or `MODEL`.

## 3. Upload the ISO

In the Proxmox web page, select your node's `local` storage, then **ISO Images → Upload**.

From WSL, Windows can reach the file at `\\wsl.localhost\<distro>\home\<user>\ai-metal-out\asm-llm-os.iso`.

## 4. Create the VM

Copy `scripts/create-vm.sh` to the node. In the node's shell, first run the checks without changing anything:

```bash
bash create-vm.sh --dry-run
```

Then create and start the VM:

```bash
bash create-vm.sh --start
```

It picks the next free VM ID. Run `bash create-vm.sh --help` for options such as `--vmid` and `--cores`.

### VM settings

| Setting | Value | Notes |
|---|---|---|
| Machine | `pc` (i440fx) | |
| BIOS | SeaBIOS | With UEFI (OVMF), the screen was unusable in our tests; see [Boot tests](#boot-tests) |
| CPU type | `host` | Required to pass AVX2, FMA and F16C to the VM |
| Cores | 4 | llm.asm reports tests with 1 to 32 |
| Memory | 2048 MiB, ballooning off | |
| Disk | none | The OS and model load from the ISO into memory |
| Display | Standard VGA | 80x25 text |
| Serial port | `serial0: socket` | 115200 8N1 |
| CD drive | `ide2`, the ISO | Also the boot device |
| Network | none added | |

To do it by hand, replace `250` with an unused VM ID:

```bash
qm create 250 --name asm-llm-os --machine pc --bios seabios --cpu host --cores 4 --memory 2048 --balloon 0 --vga std --serial0 socket --ide2 local:iso/asm-llm-os.iso,media=cdrom --boot order=ide2
qm start 250
```

## 5. Chat

Open the VM's **Console** (or run `qm terminal <vmid>`) and type at the `asm-llm>` prompt.

| Command | Action |
|---|---|
| `/help` | Show commands |
| `/clear` | Clear the conversation |
| `/think`, `/nothink` | Turn reasoning mode on or off |
| `/bench` | Run the built-in speed test (clears the conversation) |
| `/halt` | Power off |
| `/reboot` | Restart |

Qwen3-0.6B is a very small model, so check its answers before relying on them.

> **Stop the VM when you're not using it.** In our test it kept all four vCPUs fully busy while waiting at the prompt (399.5% of one host thread over 10 seconds). Use `/halt` or `qm stop <vmid>`.

## Tested result

One setup, one run, on an Intel Core i7-7700 host with 4 vCPUs and 2048 MiB:

| Measure | Result |
|---|---|
| Boot time reported by the OS (not total VM start time) | 73.97 ms |
| `/bench` prompt processing | 25 tokens, 61.29 tok/s |
| `/bench` decode | 53 tokens, 46.89 tok/s |

Your results will depend on your hardware and load.

## Boot tests

The release `v0.1.0` ISO was tested in five virtual setups on Proxmox VE (i7-7700 host, CPU type `host`, 4 vCPUs, 2048 MiB), one run each. In every setup the OS booted and ran `/bench` over serial, at about 47 to 48 tok/s decode.

| Firmware, machine, boot media | Screen | Typing on the virtual keyboard |
|---|---|---|
| SeaBIOS, `pc`, CD | Works | Works |
| SeaBIOS, `q35`, CD | Works | Works |
| UEFI (OVMF), `q35`, CD | **Unusable:** stayed on boot messages, including `error: no suitable video mode found` | Could not be checked on screen |
| SeaBIOS, `q35`, virtual USB drive and USB keyboard | Works | **Did not work** |
| UEFI (OVMF), `q35`, virtual USB drive and USB keyboard | **Unusable**, same as above | Could not be checked on screen |

The UEFI tests used Proxmox's temporary EFI variables disk (no `efidisk` configured). Secure Boot was not tested.

**Physical PCs have not been tested.** If you try one:
- Use Legacy BIOS or CSM mode if you want the chat on screen. In UEFI mode you may need a serial port.
- USB keyboard support is unverified. llm.asm lists only PS/2 and serial input. A BIOS "USB Legacy Support" option might help, but our virtual test does not show whether it will.
- The CPU still needs AVX2, FMA and F16C.

## Troubleshooting

| Problem | What to check |
|---|---|
| Script says the CPU lacks a feature | Use a node with a supported CPU |
| VM doesn't boot under SeaBIOS | Rebuild with `build-iso.sh`. Without `grub-pc-bin`, llm.asm's ISO script can fall back to a UEFI-only image |
| Keyboard doesn't respond | Use the Proxmox console or serial. llm.asm lists PS/2 and serial input only, not USB |
| Quick local test with `make os-run` fails | That llm.asm target needs QEMU and KVM access |

## License

The scripts and documentation written for this repository are under the [MIT License](LICENSE). llm.asm, Qwen3-0.6B, GRUB and other third-party work keep their own licenses; see [CREDITS.md](CREDITS.md).

## Sharing the ISO

A prebuilt ISO is attached to this repository's **Releases** page; you can upload it to Proxmox instead of doing steps 1 and 2. It is not committed to the repository itself, because it is larger than GitHub's 100 MiB file limit. It bundles other projects' software and model weights, so read [CREDITS.md](CREDITS.md#if-you-share-a-built-iso) before sharing it or making a release public.
