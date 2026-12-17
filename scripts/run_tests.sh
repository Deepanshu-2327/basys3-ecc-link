#!/usr/bin/env bash
# Runs every testbench in tb/ with Icarus Verilog and stops on the first failure.
# Needs iverilog >= 11  (Ubuntu: sudo apt install iverilog, macOS: brew install icarus-verilog)
set -euo pipefail
cd "$(dirname "$0")/.."

BUILD=build
mkdir -p "$BUILD"
RTL=$(find rtl -name '*.v' | sort)
failed=0

# run <name> <pass-pattern> <iverilog args...>
run() {
  local name=$1 pass=$2; shift 2
  printf '%-44s' "$name"
  if ! iverilog -g2012 -o "$BUILD/$name.vvp" "$@" 2> "$BUILD/$name.compile.log"; then
    echo "COMPILE ERROR"; cat "$BUILD/$name.compile.log"; failed=1; return
  fi
  (cd "$BUILD" && vvp -n "$name.vvp") > "$BUILD/$name.log"
  if grep -qE "$pass" "$BUILD/$name.log" && ! grep -qE "FAIL|Mismatch" "$BUILD/$name.log"; then
    echo "PASS   $(grep -E "$pass" "$BUILD/$name.log" | tail -1 | sed 's/^ *//')"
  else
    echo "FAIL"; tail -20 "$BUILD/$name.log"; failed=1
  fi
}

run hamming_distance8     "total failed:0"          $RTL tb/tb_hamming_distance8.v
run secded_system         "total failed:0"          $RTL tb/tb_secded_system.v
run button_conditioner    "TEST RESULT: PASS"       $RTL tb/tb_button_conditioner.v
for cpt in 4 7 16; do
  run "protected_transmitter_cpt$cpt" "TEST RESULT: PASS" \
      -Ptb_protected_transmitter.CYCLES_PER_TICK=$cpt $RTL tb/tb_protected_transmitter.v
done
run serial_loopback       "TEST RESULT: PASS"       $RTL tb/tb_serial_loopback.v
for cpt in 2 4 7 16; do
  run "serial_loopback_full_cpt$cpt" "frames: [0-9]+ +checks: [0-9]+ +failures: 0" \
      -Ptb_serial_loopback_full.CYCLES_PER_TICK=$cpt $RTL tb/tb_serial_loopback_full.v
done
run lab6d_top             "ALL LAB 6d TESTS SUCCESSFUL" $RTL boards/06_link_board/lab6d_top.v tb/tb_lab6d_top.v

# early labs: waveform-only testbenches, so they only need to build and run cleanly
run gates                 "AND=1"                       boards/01_gates/gates.v tb/tb_gates.v
run segment_display       "seg=0010000"                       boards/02_digit/segment_display.v tb/tb_segment_display.v

# board wrappers for labs 4b and 5b: must elaborate with the shared RTL
for top in 04_hamming_board/hamming_board 05_secded_board/secded_board; do
  printf '%-44s' "elaborate $(basename $top)"
  if iverilog -g2012 -o "$BUILD/$(basename $top).vvp" $RTL "boards/$top.v" 2> "$BUILD/elab.log"; then
    echo "OK"; else echo "FAIL"; cat "$BUILD/elab.log"; failed=1; fi
done

exit $failed
