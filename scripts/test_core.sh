#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

"${PYTHON:-python3}" - "$tmp/xkcp.hex" <<'PY'
import sys
sys.path.insert(0, "model")
from vectors.parse_xkcp import parse

with open(sys.argv[1], "w", encoding="ascii") as out:
    for example in parse()["examples"]:
        states = [example["initial_state"]] + [
            example["rounds"][i]["iota"] for i in range(24)
        ]
        for state in states:
            # Lane 0 occupies bits 63:0 of the packed RTL port.
            out.write("".join(f"{lane:016x}" for row in reversed(state)
                              for lane in reversed(row)) + "\n")
PY

"${IVERILOG:-iverilog}" -g2012 -Wall -Irtl -s keccak_core_tb -o "$tmp/core" \
    rtl/keccak_round.sv rtl/keccak_core.sv tb/keccak_core_tb.sv
"${VVP:-vvp}" "$tmp/core" "+vectors=$tmp/xkcp.hex" "$@"
