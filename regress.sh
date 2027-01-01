#!/usr/bin/env bash
set -euo pipefail

# Regression runner for APB-UART (EF_UART_APB) UVM testbench
SEEDS=3
COVER_TYPES="bcesft"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --seeds) SEEDS="$2"; shift 2 ;;
        *) echo "Unknown argument: $1"; exit 1 ;;
    esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SIM_DIR="$SCRIPT_DIR/sim"
REG_DIR="$SIM_DIR/regress"
COV_DIR="$SIM_DIR/coverage"

mkdir -p "$SIM_DIR/log" "$REG_DIR" "$COV_DIR"
rm -rf "$SIM_DIR/work" "$REG_DIR"/*.ucdb "$REG_DIR"/*.log "$COV_DIR"/*.txt

cd "$SIM_DIR"
vlib work > /dev/null

echo "=== Compiling EF_UART RTL (coverage=$COVER_TYPES) + UVM TB ==="
vlog +incdir+../rtl +cover=$COVER_TYPES -f ../rtl.f -l log/compile_rtl.log > /dev/null
vlog -sv +incdir+../rtl +incdir+../tb +incdir+../tc -f ../tb.f -l log/compile_tb.log > /dev/null

DIRECTED_TESTS=(
    tc_reg_reset
    tc_reg_rw
    tc_tx_basic
    tc_rx_basic
    tc_frame_formats
    tc_baudrate
    tc_loopback
    tc_fifo_ctrl
    tc_error_flags
    tc_match_timeout
    tc_reset_mid_op
)

RANDOM_TESTS=(
    tc_tx_rx_random
    tc_irq_random
    tc_stress_random
)

PASS_CNT=0
FAIL_CNT=0

run_one() {
    local label="$1"
    local testname="$2"
    local extra_opts="$3"
    local log="regress/${label}.log"
    local ucdb="regress/${label}.ucdb"

    # shellcheck disable=SC2086
    vsim -c -coverage -onfinish stop -voptargs=+acc -assertdebug \
        +UVM_TESTNAME="$testname" $extra_opts \
        -l "$log" work.tb_top \
        -do "coverage save -onexit ${ucdb}; run -all; quit -f" > /dev/null 2>&1 || true

    if grep -q "UVM_ERROR :    0" "$log" \
       && grep -q "UVM_FATAL :    0" "$log" \
       && grep -q "TEST RESULT: PASS" "$log" \
       && ! grep -q "Assertion error" "$log" \
       && ! grep -q "\[SVA\]" "$log"; then
        printf "%-30s %-8s %s\n" "$label" "PASS" "sim/$log"
        PASS_CNT=$((PASS_CNT + 1))
    else
        printf "%-30s %-8s %s\n" "$label" "FAIL" "sim/$log"
        FAIL_CNT=$((FAIL_CNT + 1))
    fi
}

printf "\n%-30s %-8s %s\n" "TEST" "STATUS" "LOG"
printf "%-30s %-8s %s\n" "------------------------------" "--------" "----------------------------------"

for t in "${DIRECTED_TESTS[@]}"; do
    run_one "$t" "$t" "-sv_seed 1"
done

for t in "${RANDOM_TESTS[@]}"; do
    for ((s = 1; s <= SEEDS; s++)); do
        run_one "${t}_seed${s}" "$t" "-sv_seed ${s}"
    done
done

echo ""
echo "=== Merging coverage (vcover merge) ==="
vcover merge regress/merged.ucdb regress/*.ucdb > /dev/null
vcover report -output coverage/summary_report.txt regress/merged.ucdb > /dev/null
vcover report -zeros -details -code "$COVER_TYPES" -cvg -assert -output coverage/detail_report.txt regress/merged.ucdb > /dev/null
vcover report -details -recursive -code "$COVER_TYPES" -instance /tb_top/dut -output coverage/rtl_code.txt regress/merged.ucdb > /dev/null

echo "=== Summary: $PASS_CNT PASS / $FAIL_CNT FAIL (SEEDS=$SEEDS) ==="
grep -E "TOTAL COVERGROUP COVERAGE|TOTAL DIRECTIVE COVERAGE|TOTAL ASSERTION COVERAGE" coverage/summary_report.txt || true
grep -E "Total Coverage By Instance" coverage/rtl_code.txt || true

if [[ $FAIL_CNT -ne 0 ]]; then
    exit 1
fi
