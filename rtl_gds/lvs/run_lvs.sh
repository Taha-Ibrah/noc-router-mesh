#!/usr/bin/env bash
# Verify the finished GDS; reuse physical extraction only when its inputs match.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
KLAYOUT="/Applications/klayout.app/Contents/MacOS/klayout"
OPENROAD="/Users/taha.ibrah/Downloads/eda/tools/OpenROAD/bin/openroad"
export PDK_ROOT="${PDK_ROOT:-$HOME/.ciel}"
export PDK=sky130A

INPUT="$PROJECT_DIR/build/openroad/noc_mesh_finished.gds"
DATABASE="$PROJECT_DIR/build/openroad/noc_mesh_finished.odb"
REFERENCE="$PROJECT_DIR/build/lvs/noc_mesh_reference.spice"
RUNSET="$SCRIPT_DIR/noc_mesh_lvs.lylvs"
PDK_DECK="$PDK_ROOT/$PDK/libs.tech/klayout/lvs/sky130.lvs"
MODELS="$PDK_ROOT/$PDK/libs.ref/sky130_fd_sc_hd/spice/sky130_fd_sc_hd.spice"
REPORT_DIR="$PROJECT_DIR/reports/drc_lvs"
CACHE="$PROJECT_DIR/build/lvs/noc_mesh_connectivity.l2n"

FRESH=false
case "${1:-}" in
  "") ;;
  --fresh) FRESH=true ;;
  *) printf 'Usage: bash lvs/run_lvs.sh [--fresh]\n' >&2; exit 2 ;;
esac
if (( $# > 1 )); then
  printf 'Usage: bash lvs/run_lvs.sh [--fresh]\n' >&2
  exit 2
fi

for FILE in "$KLAYOUT" "$OPENROAD" "$INPUT" "$DATABASE" "$RUNSET" "$PDK_DECK" "$MODELS"; do
  [[ -s "$FILE" ]] || { printf 'Required LVS file missing: %s\n' "$FILE" >&2; exit 1; }
done
[[ -x "$KLAYOUT" ]] || { printf 'KLayout is not executable: %s\n' "$KLAYOUT" >&2; exit 1; }
mkdir -p "$REPORT_DIR" "$(dirname "$CACHE")"

# A failed new run must not leave an older PASS database at the current path.
rm -f -- "$REPORT_DIR/noc_mesh_grouped.lvsdb" "$REPORT_DIR/noc_mesh_grouped_extracted.cir"
: > "$REPORT_DIR/noc_mesh_lvs_grouped.log"

# OpenROAD classifies decaps as fillers. Include them so active decap devices
# are present in the reference; ordinary empty fill/tap models purge normally.
NOC_LVS_DB="$DATABASE" NOC_LVS_BUILD_DIR="$(dirname "$REFERENCE")" \
NOC_LVS_MODELS="$MODELS" "$OPENROAD" -exit /dev/stdin <<'TCL' \
  2>&1 | tee "$REPORT_DIR/noc_mesh_reference.log"
read_db $::env(NOC_LVS_DB)
set MODELS $::env(NOC_LVS_MODELS)
set BUILD_DIR $::env(NOC_LVS_BUILD_DIR)
set TOP_CDL [file join $BUILD_DIR noc_mesh_top.cdl]
write_cdl -include_fillers -masters $MODELS $TOP_CDL
set OUTPUT [open [file join $BUILD_DIR noc_mesh_reference.spice] w]
puts $OUTPUT ".include \"$MODELS\""
set INPUT [open $TOP_CDL r]
fcopy $INPUT $OUTPUT
close $INPUT
close $OUTPUT
TCL

# The reference is read afresh on every run. This key guards the physical cache.
VERSION="$("$KLAYOUT" -v)"
KEY="$(
  { printf '%s\n' "$VERSION"; shasum -a 256 "$INPUT" "$RUNSET" "$SCRIPT_DIR/run_lvs.sh" "$PDK_DECK" "$MODELS"; } |
    shasum -a 256 | cut -d ' ' -f 1
)"
RESUME=false
if [[ "$VERSION" == "KLayout 0.30.12" && "$FRESH" == false && -s "$CACHE" && -s "$CACHE.sha256" ]] &&
   [[ "$(cat "$CACHE.sha256")" == "$KEY" ]]; then
  RESUME=true
fi

"$KLAYOUT" -b -d 20 -r "$RUNSET" \
  -rd input="$INPUT" \
  -rd top_cell=noc_mesh \
  -rd schematic="$REFERENCE" \
  -rd report="$REPORT_DIR/noc_mesh_grouped.lvsdb" \
  -rd target_netlist="$REPORT_DIR/noc_mesh_grouped_extracted.cir" \
  -rd run_mode=deep \
  -rd thr=4 \
  -rd convert_subckts=true \
  -rd scale=true \
  -rd lvs_sub=VSS \
  -rd schematic_simplify=true \
  -rd noc_cache="$CACHE" \
  -rd noc_key="$KEY" \
  -rd noc_resume="$RESUME" \
  2>&1 | tee "$REPORT_DIR/noc_mesh_lvs_grouped.log"
