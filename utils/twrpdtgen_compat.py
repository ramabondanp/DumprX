#!/usr/bin/env python3
"""Run twrpdtgen while tolerating legacy 3/4-column recovery.fstab entries."""

from sebaubuntu_libs.libandroid.fstab import Fstab, FstabEntry


def _from_entry(cls, line):
	parts = line.split()
	if len(parts) >= 5:
		src, mount_point, fs_type, mnt_flags, fs_flags = parts[:5]
		return cls(src, mount_point, fs_type, mnt_flags.split(','), fs_flags.split(','))

	if len(parts) >= 3:
		# Legacy format: <mount_point> <fs_type> <device> [device2]
		mount_point, fs_type, src = parts[0], parts[1], parts[2]
		return cls(src, mount_point, fs_type, [], [])

	raise ValueError(f"malformed fstab entry: {line!r}")


def _fstab_init(self, fstab):
	self.fstab = fstab
	self.entries = []

	for raw_line in fstab.read_text(errors="replace").splitlines():
		line = raw_line.strip()
		if not line or line.startswith("#"):
			continue
		try:
			self.entries.append(FstabEntry.from_entry(line))
		except ValueError:
			continue


FstabEntry.from_entry = classmethod(_from_entry)
Fstab.__init__ = _fstab_init

from twrpdtgen.main import main  # noqa: E402


if __name__ == "__main__":
	main()
