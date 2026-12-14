# Robinhood Kernel

Custom kernel for **Redmi Note 14 Pro 5G (`malachite`)**.

By **@dv_Achraf** (Telegram).

| | |
|---|---|
| Version | **v1.2** |
| Linux | **6.1.157** |
| Root | KernelSU-Next |
| Tested on | HyperOS 3 (Android 16) |

## Features

- Based on the stock HyperOS kernel (6.1.157)
- ColorOS ports support
- Power profile: less heat, better battery
- Baseband-guard: protects critical partitions from root apps
- KernelSU-Next built in, with SuSFS v2.4.0
- Flash with Kernel Flasher or recovery
- Kernel name: `6.1.157-Robinhood-v1.2`

## Robinhood Control

Bypass charging module for KernelSU / Magisk:

- Manual on/off
- Auto in games
- Charge limit (default 80%)
- Low battery guard
- WebUI in KernelSU Manager

## Robinhood Performance

Performance mode module for KernelSU / Magisk:

- Off / Auto in games / On
- Adjustable CPU minimum speed (the maximum is not changed)
- Heat guard
- WebUI in KernelSU Manager

## Download

See **Releases**.

## Flash

1. Bootloader unlocked. **Keep your stock `boot.img`** (same ROM version) on a PC.
2. Flash the zip with **Kernel Flasher** or a custom recovery.
3. If it does not boot: `fastboot flash boot boot.img`.

Only for malachite.

## Forks

Forks are welcome. Keep the credit to **@dv_Achraf** (Telegram) in your README and releases.

## License

GPL-2.0, same as the Linux kernel.
