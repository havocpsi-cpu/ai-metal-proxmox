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
| Machine | `q35` | Started much faster than `pc` in our [performance tests](#performance-tests) |
| BIOS | SeaBIOS | With UEFI (OVMF), the screen was unusable in our tests; see [Boot tests](#boot-tests) |
| CPU type | `host` | Required to pass AVX2, FMA and F16C to the VM |
| Cores | 2 | Best balance on our test host; use `--cores` to change it. llm.asm reports tests with 1 to 32 |
| Memory | 2048 MiB, ballooning off | |
| Disk | none | The OS and model load from the ISO into memory |
| Display | Standard VGA | 80x25 text |
| Serial port | `serial0: socket` | 115200 8N1 |
| CD drive | `ide2`, the ISO | Also the boot device |
| Network | none added | |

To do it by hand, replace `250` with an unused VM ID:

```bash
qm create 250 --name asm-llm-os --machine q35 --bios seabios --cpu host --cores 2 --memory 2048 --balloon 0 --vga std --serial0 socket --ide2 local:iso/asm-llm-os.iso,media=cdrom --boot order=ide2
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

> **Stop the VM when you're not using it.** In our tests it kept all its vCPUs busy while waiting at the prompt: about 2 host threads with 2 cores, and about 4 with 4 cores. Use `/halt` or `qm stop <vmid>`.

## Performance tests

Release `v0.1.0` ISO on one Intel Core i7-7700 host (4 physical cores, 8 threads), SeaBIOS, CD boot, 2048 MiB. Other services were running on the host, so treat small differences with caution. Your results will depend on your hardware and load.

**Time from starting the VM's CPU to the chat prompt** (4 cores, three fresh VMs per machine type, alternating). This includes firmware, boot loader and loading the model. The much shorter "Boot" time shown by the OS does not.

| Machine | Runs | Median |
|---|---|---|
| `pc` | 50.0, 50.2, 50.6 s | 50.2 s |
| `q35` | 7.4, 7.4, 7.6 s | 7.4 s |

We have not confirmed why `pc` is slower.

**Core count** (`q35`, median of three `/bench` runs on one VM per core count):

| vCPUs | Decode tok/s | Prompt tok/s | Idle CPU, in host threads |
|---|---|---|---|
| 1 | 33.19 | 46.86 | about 1 |
| **2** | **43.87** | **61.79** | **about 2** |
| 4 | 46.20 | 66.73 | about 4 |
| 6 | 45.18 | 64.15 | about 6 |
| 8 | 39.16 | 62.57 | about 7.7 |

On this host, 2 cores gave about 95% of the 4-core decode speed with half the idle CPU use. Choose `--cores 4` if you want the fastest result we measured. The best count may differ on other CPUs.

## Boot tests

The release `v0.1.0` ISO was tested in five virtual setups on Proxmox VE (i7-7700 host, CPU type `host`, 4 vCPUs, 2048 MiB). In every setup the OS booted and ran `/bench` over serial, at about 45 to 47 tok/s decode (median of three runs). Keyboard results were judged from the serial output, so they could be checked even where the screen was unusable.

| Firmware, machine, boot media | Screen | Typing on the virtual keyboard |
|---|---|---|
| SeaBIOS, `pc`, CD | Works | Works |
| SeaBIOS, `q35`, CD | Works | Works |
| UEFI (OVMF), `q35`, CD | **Unusable:** stayed on boot messages, including `error: no suitable video mode found` | Works (non-USB virtual keyboard) |
| SeaBIOS, `q35`, virtual USB drive and USB keyboard | Works | **Did not work** |
| UEFI (OVMF), `q35`, virtual USB drive and USB keyboard | **Unusable**, same as above | **Did not work** |

The UEFI tests used Proxmox's temporary EFI variables disk (no `efidisk` configured). Secure Boot was not tested.

**Physical PCs have not been tested.** If you try one:
- Use Legacy BIOS or CSM mode if you want the chat on screen. In UEFI mode you may need a serial port.
- USB keyboard support is unverified. llm.asm lists only PS/2 and serial input. A BIOS "USB Legacy Support" option might help, but our virtual test does not show whether it will.
- The CPU still needs AVX2, FMA and F16C.

## Troubleshooting

| Problem | What to check |
|---|---|
| Script says the CPU lacks a feature | Use a node with a supported CPU |
| VM takes about 50 seconds to reach the prompt | Check the machine type. With the VM stopped, `qm set <vmid> --machine q35` switches it |
| VM doesn't boot under SeaBIOS | Rebuild with `build-iso.sh`. Without `grub-pc-bin`, llm.asm's ISO script can fall back to a UEFI-only image |
| Keyboard doesn't respond | Use the Proxmox console or serial. llm.asm lists PS/2 and serial input only, not USB |
| Quick local test with `make os-run` fails | That llm.asm target needs QEMU and KVM access |

## License

The scripts and documentation written for this repository are under the [MIT License](LICENSE). llm.asm, Qwen3-0.6B, GRUB and other third-party work keep their own licenses; see [CREDITS.md](CREDITS.md).

## Sharing the ISO

A prebuilt ISO is attached to this repository's **Releases** page; you can upload it to Proxmox instead of doing steps 1 and 2. It is not committed to the repository itself, because it is larger than GitHub's 100 MiB file limit. It bundles other projects' software and model weights, so read [CREDITS.md](CREDITS.md#if-you-share-a-built-iso) before sharing it or making a release public.
