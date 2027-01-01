# Makefile for APB-UART (EF_UART_APB) UVM Testbench (WSL2 + QuestaSim)
SHELL := /usr/bin/env bash
export PATH := $(HOME)/.local/bin:$(PATH)
.DEFAULT_GOAL := help

ifeq ($(wildcard config.mk),)
$(error Missing config.mk in $(CURDIR))
endif
include config.mk

SIM_DIR    := sim
LOG_DIR    := $(SIM_DIR)/log
COV_DIR    := $(SIM_DIR)/coverage
RTL_FILE   := rtl.f
TB_FILE    := tb.f

RTL_OPTS   := +incdir+../rtl $(RTL_FLAGS)
TB_OPTS    := -sv +incdir+../rtl +incdir+../tb +incdir+../tc $(VLOG_FLAGS)
VSIM_OPTS  := -c -onfinish stop -voptargs=+acc -assertdebug \
              +UVM_TESTNAME=$(UVM_TEST) -sv_seed $(SEED) $(VSIM_FLAGS)

UCDB_SRC   := $(if $(wildcard $(SIM_DIR)/regress/merged.ucdb),regress/merged.ucdb,coverage.ucdb)

.PHONY: all all_cov all_wave build build_cov run run_cov regress wave gen_cov gen_html clean help

all: build run
all_cov: build_cov run_cov gen_cov
all_wave: build run wave

build:
	@mkdir -p $(LOG_DIR)
	@echo "=== [BUILD] Compiling EF_UART RTL ==="
	cd $(SIM_DIR) && (test -d work || vlib work) && vlog $(RTL_OPTS) -f ../$(RTL_FILE) -l log/compile_rtl.log
	@if grep -qvE '^[[:space:]]*(//|#|$$)' $(TB_FILE); then \
		echo "=== [BUILD] Compiling UVM TB ==="; \
		cd $(SIM_DIR) && vlog $(TB_OPTS) -f ../$(TB_FILE) -l log/compile_tb.log; \
	else \
		echo "=== [BUILD] tb.f has no files yet (RTL-only build OK) ==="; \
	fi

build_cov:
	@mkdir -p $(LOG_DIR)
	@echo "=== [BUILD_COV] Compiling RTL with coverage ($(COVER_TYPES)) ==="
	cd $(SIM_DIR) && rm -rf work && vlib work && vlog $(RTL_OPTS) +cover=$(COVER_TYPES) -f ../$(RTL_FILE) -l log/compile_rtl_cov.log
	@if grep -qvE '^[[:space:]]*(//|#|$$)' $(TB_FILE); then \
		echo "=== [BUILD_COV] Compiling UVM TB ==="; \
		cd $(SIM_DIR) && vlog $(TB_OPTS) -f ../$(TB_FILE) -l log/compile_tb_cov.log; \
	fi

run:
	@echo "=== [RUN] Running $(UVM_TEST) (seed=$(SEED)) ==="
	cd $(SIM_DIR) && vsim $(VSIM_OPTS) -l sim.log -wlf vsim.wlf work.$(TB_MODULE) \
		-do "log -r /*; run -all; quit -f"
	@echo "=== [RUN] Done (see $(SIM_DIR)/sim.log) ==="

run_cov:
	@echo "=== [RUN_COV] Running $(UVM_TEST) with coverage (seed=$(SEED)) ==="
	cd $(SIM_DIR) && vsim -coverage $(VSIM_OPTS) -l sim.log -wlf vsim.wlf work.$(TB_MODULE) \
		-do "coverage save -onexit coverage.ucdb; log -r /*; run -all; quit -f"
	@echo "=== [RUN_COV] Done (see $(SIM_DIR)/coverage.ucdb) ==="

regress:
	@echo "=== [REGRESS] Running APB-UART regression (SEEDS=$(SEEDS)) ==="
	bash ./regress.sh --seeds $(SEEDS)

wave:
	@test -f $(SIM_DIR)/vsim.wlf || (echo "Missing $(SIM_DIR)/vsim.wlf. Run 'make all' first." && exit 1)
	@echo "=== [WAVE] Opening waveform (radix=$(RADIX)) ==="
	cd $(SIM_DIR) && vsim -gui -view vsim.wlf -do "add wave -r /*; radix -$(RADIX)" &

gen_cov:
	@mkdir -p $(COV_DIR)
	@test -f $(SIM_DIR)/$(UCDB_SRC) || (echo "Missing UCDB. Run 'make regress' or 'make all_cov' first." && exit 1)
	@echo "=== [GEN_COV] Generating text reports from $(UCDB_SRC) ==="
	cd $(SIM_DIR) && vcover report -output coverage/summary_report.txt $(UCDB_SRC)
	cd $(SIM_DIR) && vcover report -zeros -details -code $(COVER_TYPES) -cvg -assert -output coverage/detail_report.txt $(UCDB_SRC)
	cd $(SIM_DIR) && vcover report -details -recursive -code $(COVER_TYPES) -instance /tb_top/dut -output coverage/rtl_code.txt $(UCDB_SRC)
	@echo "=== [GEN_COV] Reports saved in $(COV_DIR)/ ==="

gen_html:
	@mkdir -p $(COV_DIR)
	@test -f $(SIM_DIR)/$(UCDB_SRC) || (echo "Missing UCDB. Run 'make regress' or 'make all_cov' first." && exit 1)
	@echo "=== [GEN_HTML] Generating HTML report from $(UCDB_SRC) ==="
	cd $(SIM_DIR) && vcover report -html -htmldir coverage/html -testhitdataAll -code $(COVER_TYPES) -cvg -assert $(UCDB_SRC)
	@echo "=== [GEN_HTML] Open $(COV_DIR)/html/index.html ==="

clean:
	@echo "=== [CLEAN] Removing $(SIM_DIR)/ ==="
	rm -rf $(SIM_DIR)

help:
	@echo ""
	@echo "=== APB-UART UVM Makefile (WSL2 + QuestaSim) ==="
	@echo "  make build       : Compile RTL + UVM testbench"
	@echo "  make run         : Run single test (UVM_TEST=$(UVM_TEST))"
	@echo "  make all         : build + run"
	@echo "  make all_cov     : build_cov + run_cov + gen_cov"
	@echo "  make regress     : Run full regression (SEEDS=$(SEEDS))"
	@echo "  make wave        : Open QuestaSim waveform viewer"
	@echo "  make gen_cov     : Generate text coverage reports"
	@echo "  make gen_html    : Generate HTML coverage report"
	@echo "  make clean       : Remove sim/ outputs"
	@echo ""
