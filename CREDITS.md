# Credits

This repository only packages other people's work for Proxmox VE. All credit for the OS and the model goes to their authors. This is an unofficial project, not endorsed by them.

## llm.asm

- Project: https://github.com/alesha-pro/llm.asm
- Author: **Alexey Fateev** ([alesha-pro](https://github.com/alesha-pro))
- License: MIT, Copyright (c) 2026 Alexey Fateev (alesha-pro). Full text: [licenses/llm.asm-LICENSE](licenses/llm.asm-LICENSE)

Everyone listed as a commit author in the git history up to commit `677cd6c`, by the name recorded there, with commit counts. The history covers the whole llm.asm repository, not only the bare-metal OS.

| Commit author | Commits |
|---|---:|
| Alexey Fateev | 24 |
| Kevin Griffin | 4 |
| Life-Buoy | 2 |
| Asad Faizee | 1 |
| fengqiaoqu | 1 |
| HankGrimm | 1 |
| laopan | 1 |
| Leo Camus | 1 |
| Quantum-Quasar | 1 |
| shi-wang | 1 |
| Tekin Tian | 1 |
| tekintian | 1 |

"Tekin Tian" and "tekintian" are listed separately, as recorded. For the current list, see the [contributors page](https://github.com/alesha-pro/llm.asm/graphs/contributors).

## Qwen3-0.6B

- Model: https://huggingface.co/Qwen/Qwen3-0.6B
- Authors: **Qwen Team** (Alibaba Cloud)
- License: [Apache License 2.0](licenses/Apache-2.0.txt), Copyright 2024 Alibaba Cloud
- Revision used by the build: `c1899de289a04d12100db370d81485cdf75e47ca`
- **Modification notice:** the ISO contains a converted copy of the weights. llm.asm's `export_weights.py` quantizes the weight matrices from BF16 to Q8_0 (int8 with FP16 block scales), stores other weights as FP32, and packs them with the tokenizer into one `.asmbin` file.

```bibtex
@misc{qwen3technicalreport,
      title={Qwen3 Technical Report},
      author={Qwen Team},
      year={2025},
      eprint={2505.09388},
      archivePrefix={arXiv},
      primaryClass={cs.CL},
      url={https://arxiv.org/abs/2505.09388}
}
```

## Boot loader and build tools

- [GNU GRUB](https://www.gnu.org/software/grub/), GPL version 3 or later. Its boot files are **included in the ISO**. License text: [licenses/GPL-3.txt](licenses/GPL-3.txt)
- The ISO also includes GRUB's `unicode.pf2` font, generated from GNU Unifont (see below).
- Also used to build: [NASM](https://www.nasm.us/), [GNU Binutils](https://www.gnu.org/software/binutils/), [GNU xorriso](https://www.gnu.org/software/xorriso/), [GNU mtools](https://www.gnu.org/software/mtools/), Python and [NumPy](https://numpy.org/).
- [Proxmox VE](https://www.proxmox.com/) is the virtualization platform these instructions target.

## GNU Unifont

- Project: https://unifoundry.com/unifont/
- Used in the ISO as `boot/grub/fonts/unicode.pf2`, a copy of the file in Ubuntu's `grub2-common 2.14-2ubuntu2.1`, which stores it in GRUB's PF2 font format. Ubuntu's amd64 build record for GRUB lists `xfonts-unifont 1:16.0.04-1build1`.
- Font license: dual-licensed under the **SIL Open Font License 1.1** and the **GNU GPL version 2 or later with the GNU font embedding exception**. See [licenses/Unifont-LICENSE.txt](licenses/Unifont-LICENSE.txt), the publisher's license text retrieved on 2026-11-30. The `COPYING` file in the 16.0.04 source states the same two options for the font files, except two `jiskan16` source files, which it lists as public domain.
- Copyright holders, as listed in [Ubuntu's copyright record](licenses/Unifont-Ubuntu-copyright.txt): Jungshik Shin, Roman Czyborra, Qianqian Fang, Luis Alejandro Gonzalez Miranda, Paul Hardy, Andrew Miller, David Corbett and Johnnie Weaver. That record's dates end in 2019, so it may not name later contributors. Ubuntu's record lists GPL 2+ only and does not mention the Open Font License or the embedding exception.

## Other files in the tested ISO

- The GRUB module and support files are identical to files in Ubuntu's `grub-pc-bin` and `grub-efi-amd64-bin` packages. Most module license tags read GPLv3 or GPLv3+; some read GPLv2+, and one file has no tag.
- `grub-mkrescue` adds Mac-style paths such as `System/Library/CoreServices/boot.efi` and `mach_kernel`. In the tested ISO, `boot.efi` is identical to the GRUB EFI program, `mach_kernel` is empty, and the version file names GRUB. No Apple software was identified.
- Not reviewed: copyright notices in individual GRUB source files, and whether `mtools` places any of its own boot code in the EFI image.

## If you share a built ISO

This is a practical checklist, not legal advice. Release `v0.1.0` has the two GRUB source packages named below attached beside its ISO. If you build or publish a different ISO, attach the source matching your own build.

1. **GRUB (GPLv3, section 6):** if you offer the ISO for download, also offer the matching GRUB source from the same place, or give clear directions next to the ISO to where it is available at no charge. You remain responsible for it staying available. Use the exact source versions of the GRUB packages on your build machine. The tested build used Ubuntu source packages `grub2 2.14-2ubuntu2.1` and `grub2-unsigned 2.14-2ubuntu1`. Check yours with:
   ```bash
   dpkg-query -W -f='${Package} ${source:Package} ${source:Version}\n' grub-common grub-pc-bin grub-efi-amd64-bin
   ```
   Also check the other files that `grub-mkrescue` adds to your ISO, including the font and the source matching your own build.
2. **Qwen3-0.6B (Apache 2.0):** include the license, the copyright notice and the modification notice above. The model's file list showed no NOTICE file.
3. **llm.asm (MIT):** include its copyright and license notice.
4. The ISO itself does not contain these notices, so publish them alongside it.
5. A GitHub release file must be under 2 GiB. The tested ISO is about 626 MiB.
