# GEN-DPC main NVMe drive on a two-lane slot

## Symptom

The 2 TB Lexar NM790, which holds `/`, `/nix/store` and `/boot`, reads at
about 1.45 GB/s. The drive itself is a PCIe 4.0 x4 model. Found on 2026-11-15
while measuring read speed for the vibroflot research repository.

Measured with a 4 GiB file read twice with the page cache bypassed:

```console
$ dd if=target/disk-test.bin of=/dev/null bs=4M iflag=direct status=progress
4294967296 bytes (4.3 GB, 4.0 GiB) copied, 3.05705 s, 1.4 GB/s
4294967296 bytes (4.3 GB, 4.0 GiB) copied, 2.80137 s, 1.5 GB/s
```

## Cause

The two NVMe drives are in each other's best slot.

The Gigabyte B450 AORUS PRO WIFI has two M.2 slots for drives. Gigabyte's
specification lists `M2A_SOCKET` as "PCIe 3.0 x4/x2" and `M2B_SOCKET` as
"PCIe 3.0 x2". The PCI tree shows which drive is where:

```console
$ lspci -tv
-[0000:00]-+-01.1-[01]----00.0  Samsung … SM961/PM961/SM963
           +-01.3-[02-07]--+-00.0  … 400 Series Chipset USB 3.1 xHCI …
           |               \-00.2-[03-07]--+- …
           |                               \-08.0-[07]----00.0  … Lexar NM790 …
```

- The Samsung 960 EVO 250 GB is on CPU root port `00:01.1`, linked at
  8.0 GT/s on 4 lanes. That is `M2A_SOCKET`.
- The Lexar NM790 2 TB is behind the chipset, on chipset port `03:08.0`, linked
  at 8.0 GT/s on 2 lanes. That is `M2B_SOCKET`.

The chipset port's own `max_link_width` is 2, while the Lexar's is 4, so the
slot limits it, not the drive or a fault:

```console
$ cat /sys/bus/pci/devices/0000:03:08.0/max_link_width
2
$ cat /sys/bus/pci/devices/0000:07:00.0/max_link_width
4
```

Two lanes at 8.0 GT/s carry at most about 1.97 GB/s, which matches the
measured 1.45 GB/s. The chipset's link to the CPU (`00:01.3`, 4 lanes) is
shared with USB, SATA, Ethernet and Wi-Fi as well.

The 250 GB Samsung holds a single partition that is not mounted, so the faster
slot is currently serving a drive that is not used.

## Fix

Swap the two drives: the Lexar into `M2A_SOCKET`, the Samsung into
`M2B_SOCKET`. This needs the case opened, so it is a manual step.

- Both drives are 2280 size, which both slots accept.
- The Lexar is a PCIe 4.0 drive, but this board and a Ryzen 3000 processor
  give PCIe 3.0 at most, so expect about 3.5 GB/s, roughly 2.4 times today.
- Every filesystem in `hosts/GEN-DPC/hardware.nix` is named by UUID, so the
  NixOS configuration needs no change. The kernel's `nvme0`/`nvme1` numbering
  may swap; nothing depends on it.
- The firmware's boot entry points at the EFI partition's identifier, not at a
  slot, so booting should work. If the firmware falls back to another entry,
  pick the NixOS entry once in its boot menu.
- The Windows installation on `nvme1n1p3` lives on the Lexar too and moves
  with it.

After the swap, confirm the new link:

```console
$ cat /sys/class/nvme/nvme*/device/current_link_width
```

The Lexar should report 4.

## Status

Open as of 2026-11-15. Not urgent: the owner chose to leave it until it
matters. It affects only work that reads large files from the drive, such as
streaming model weights.

## References

- [Gigabyte B450 AORUS PRO WIFI specification](https://www.gigabyte.com/Motherboard/B450-AORUS-PRO-WIFI-rev-1x/sp)
- [Tom's Hardware review of the B450 AORUS PRO WIFI](https://www.tomshardware.com/reviews/gigabyte-b450-aorus-pro-wifi,5705.html)
