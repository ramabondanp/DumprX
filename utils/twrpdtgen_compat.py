#!/usr/bin/env python3
"""Run twrpdtgen with legacy fstab tolerance and dump-derived overrides."""

import argparse
import re
import shutil
import subprocess
from pathlib import Path

from sebaubuntu_libs.libandroid.device_info import DeviceInfo
from sebaubuntu_libs.libandroid.fstab import Fstab, FstabEntry
from sebaubuntu_libs.liblogging import setup_logging
from twrpdtgen import __version__
from twrpdtgen.device_tree import DeviceTree


_OVERRIDES = {}
_FSTAB_OVERRIDE = None
_ORIG_DEVICE_INFO_INIT = DeviceInfo.__init__


def _from_entry(cls, line):
	parts = line.split()
	if len(parts) >= 5:
		src, mount_point, fs_type, mnt_flags, fs_flags = parts[:5]
		return cls(src, mount_point, fs_type, mnt_flags.split(','), fs_flags.split(','))

	if len(parts) >= 3:
		# Legacy format: <mount_point> <fs_type> <device> [flags=...]
		mount_point, fs_type, src = parts[0], parts[1], parts[2]
		flags = []
		for token in parts[3:]:
			if token.startswith("flags="):
				flags = [f for f in token[6:].split(';') if f and not f.startswith("display=")]
		return cls(src, mount_point, fs_type, [], flags)

	raise ValueError(f"malformed fstab entry: {line!r}")


def _fstab_init(self, fstab):
	self.fstab = Path(_FSTAB_OVERRIDE) if _FSTAB_OVERRIDE else fstab
	self.entries = []

	for raw_line in self.fstab.read_text(errors="replace").splitlines():
		line = raw_line.strip()
		if not line or line.startswith("#"):
			continue
		try:
			self.entries.append(FstabEntry.from_entry(line))
		except ValueError:
			continue


def _get_logical_partitions(self):
	seen = set()
	partitions = []
	for entry in self.entries:
		if not entry.is_logical() or entry.src in seen:
			continue
		seen.add(entry.src)
		partitions.append(entry)
	return partitions


def _device_info_init(self, build_prop):
	_ORIG_DEVICE_INFO_INIT(self, build_prop)
	old_manufacturer = self.manufacturer

	if _OVERRIDES.get("manufacturer"):
		self.manufacturer = _OVERRIDES["manufacturer"].split()[0].lower()
	if _OVERRIDES.get("codename"):
		codename = _OVERRIDES["codename"]
		for prefix in (_OVERRIDES.get("brand", ""), _OVERRIDES.get("manufacturer", "")):
			if prefix and codename.lower().startswith(prefix.lower() + "-"):
				codename = codename[len(prefix) + 1:]
				break
		self.codename = re.sub(r"[^A-Za-z0-9_-]+", "_", codename).strip("_").lower()
	if _OVERRIDES.get("brand"):
		self.brand = _OVERRIDES["brand"].strip()
	if _OVERRIDES.get("model"):
		self.model = _OVERRIDES["model"].strip()
	if _OVERRIDES.get("platform"):
		self.platform = _OVERRIDES["platform"].lower()
	if _OVERRIDES.get("fingerprint"):
		self.build_fingerprint = _OVERRIDES["fingerprint"]
	if _OVERRIDES.get("build_description"):
		self.build_description = _OVERRIDES["build_description"]

	if self.gms_clientid_base == f"android-{old_manufacturer}":
		self.gms_clientid_base = f"android-{self.manufacturer}"


def _install_kernel(src: Path, dest: Path, magiskboot: str):
	dest.parent.mkdir(parents=True, exist_ok=True)
	header = src.read_bytes()[:8]
	compressed = (
		header.startswith(b"\x1f\x8b")
		or header.startswith(b"\xfd7zXZ")
		or header.startswith(b"BZh")
		or header.startswith(b"\x02\x21\x4c\x18")
		or header.startswith(b"\x04\x22\x4d\x18")
	)

	if not compressed:
		shutil.copyfile(src, dest)
		return

	if magiskboot and Path(magiskboot).is_file():
		subprocess.run([magiskboot, "decompress", str(src), str(dest)], check=True)
		return

	if shutil.which("lz4") and header.startswith((b"\x02\x21\x4c\x18", b"\x04\x22\x4d\x18")):
		with dest.open("wb") as out:
			subprocess.run(["lz4", "-d", "-c", str(src)], stdout=out, check=True)
		return

	shutil.copyfile(src, dest)


def main():
	parser = argparse.ArgumentParser(prog="twrpdtgen")
	parser.add_argument("image", type=Path)
	parser.add_argument("-o", "--output", type=Path, default=Path("output"))
	parser.add_argument("--git", action="store_true")
	parser.add_argument("-d", "--debug", action="store_true")
	parser.add_argument("--manufacturer")
	parser.add_argument("--codename")
	parser.add_argument("--brand")
	parser.add_argument("--model")
	parser.add_argument("--platform")
	parser.add_argument("--fingerprint")
	parser.add_argument("--build-description")
	parser.add_argument("--fstab")
	parser.add_argument("--kernel")
	parser.add_argument("--magiskboot")
	args = parser.parse_args()

	setup_logging(args.debug)

	global _FSTAB_OVERRIDE
	_FSTAB_OVERRIDE = args.fstab if args.fstab and Path(args.fstab).is_file() else None
	for key in ("manufacturer", "codename", "brand", "model", "platform", "fingerprint", "build_description"):
		value = getattr(args, key)
		if value:
			_OVERRIDES[key] = value

	FstabEntry.from_entry = classmethod(_from_entry)
	Fstab.__init__ = _fstab_init
	Fstab.get_logical_partitions = _get_logical_partitions
	DeviceInfo.__init__ = _device_info_init

	print(f"TWRP device tree generator\nVersion {__version__}\n")

	device_tree = DeviceTree(image=args.image)
	folder = device_tree.dump_to_folder(args.output, git=args.git)

	recovery_fstab = folder / "recovery.fstab"
	if recovery_fstab.is_file():
		lines = [line for line in recovery_fstab.read_text().splitlines() if line.startswith("/")]
		recovery_fstab.write_text("\n".join(lines) + ("\n" if lines else ""))

	readme = folder / "README.md"
	if readme.is_file() and device_tree.device_info.model and device_tree.device_info.brand:
		model = device_tree.device_info.model
		brand = device_tree.device_info.brand
		if model.lower().startswith(brand.lower() + " "):
			readme.write_text(
				readme.read_text().replace(
					f"# Android device tree for {brand} {model}",
					f"# Android device tree for {model}",
					1,
				)
			)

	if args.kernel and Path(args.kernel).is_file():
		_install_kernel(Path(args.kernel), folder / "prebuilt" / "kernel", args.magiskboot or "")

	print(f"\nDone! You can find the device tree in {folder}")


if __name__ == "__main__":
	main()
