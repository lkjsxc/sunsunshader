#!/usr/bin/env python3
"""Patch a copied smoke save: enable commands, stop the clock and weather."""
import gzip
import struct
import sys
from pathlib import Path


def set_byte(data, name, value):
    key = b"\x01" + struct.pack(">H", len(name)) + name.encode()
    at = data.find(key)
    if at < 0 or data.find(key, at + 1) >= 0:
        raise SystemExit(f"Expected one byte tag {name}")
    data[at + len(key)] = value


def patch(path, values):
    data = bytearray(gzip.decompress(path.read_bytes()))
    for name, value in values.items():
        set_byte(data, name, value)
    path.write_bytes(gzip.compress(bytes(data)))


world = Path(sys.argv[1])
patch(world / "level.dat", {"allowCommands": 1})
patch(world / "data/minecraft/game_rules.dat",
      {"minecraft:advance_time": 0, "minecraft:advance_weather": 0})
