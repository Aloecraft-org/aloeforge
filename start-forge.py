#!/usr/bin/env python3
"""start-forge.py — prompt for the aloelite PIN and launch aloeforge."""

import getpass
import os
import subprocess
import sys
from pathlib import Path

FORGE_DATA = os.path.abspath(".forge-data")
dir_path = Path(FORGE_DATA)
dir_path.mkdir(parents=True, exist_ok=True)

pin = getpass.getpass("Forge PIN: ")
if not pin:
    sys.exit("empty PIN refused (an unencrypted forge doesn't need this script)")

# First-boot guard: creation is the only chance to encrypt, so make it deliberate
if not os.path.exists(os.path.join(FORGE_DATA, "forge.sqlite")):
    confirm = getpass.getpass("This is a new volume. Please confirm PIN: ")
    if confirm != pin:
        sys.exit("PINs do not match")
    print("Creating a NEW encrypted forge volume.")

env = dict(os.environ, FORGE_PIN=pin)

cmd = [
    "docker", "run", "--rm", "--name", "forge",
    "-p", "3000:3000", "-p", "2222:22",
    "--device", "/dev/fuse", "--cap-add", "SYS_ADMIN",
    "--security-opt", "apparmor=unconfined",
    "-e", "FORGE_PIN",              # no value: inherited from env, absent from argv
    "-v", f"{FORGE_DATA}:/forge",
    "aloecraft/aloeforge",
]

sys.exit(subprocess.run(cmd, env=env).returncode)