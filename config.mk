# APB-UART (EF_UART_APB) UVM Configuration (WSL2 + QuestaSim)
TB_MODULE   ?= tb_top
UVM_TEST    ?= tc_tx_basic
SEED        ?= 1
SEEDS       ?= 3
COVER_TYPES ?= bcesft
RADIX       ?= hex
RTL_FLAGS   ?=
VLOG_FLAGS  ?=
VSIM_FLAGS  ?=
