IVERILOG       := iverilog -g2012
VVP            := vvp
OPENFGPALOADER := openFPGALoader -b tangprimer20k
BUILD_DIR      := impl

BITSTREAM      := impl/pnr/lab4.fs

calc_pipe:
	$(call run_test,calc_pipe,src/calc_pipe.sv src/mul_pipe.sv src/add_pipe.sv src/half_adder.sv src/full_adder.sv src/sqrt_pipe.sv src/cbrt_pipe.sv)

mul_pipe:
	$(call run_test,mul_pipe,src/mul_pipe.sv)

add_pipe:
	$(call run_test,add_pipe,src/add_pipe.sv src/half_adder.sv src/full_adder.sv)

sqrt_pipe:
	$(call run_test,sqrt_pipe,src/sqrt_pipe.sv)

cbrt_pipe:
	$(call run_test,cbrt_pipe,src/cbrt_pipe.sv src/mul_pipe.sv)

uart_tx:
	$(call run_test,uart_tx,src/uart_tx.sv)

uart_rx:
	$(call run_test,uart_rx,src/uart_rx.sv)

uart_tx_rx:
	$(call run_test,uart_tx_rx,src/uart_rx.sv src/uart_tx.sv)

SRCS   := $(wildcard src/*.sv src/*/*.sv src/*/*.v)

bus:
	$(call run_test,bus,$(SRCS))

define run_test
	@mkdir -p $(BUILD_DIR)
	@echo "=== Building $(1) ==="
	$(IVERILOG) -o $(BUILD_DIR)/$(1) $(2) tb/$(1)_tb.sv
	@echo "\n=== Running $(1) ==="
	@cd $(BUILD_DIR) && $(VVP) $(1)
endef

.PHONY: calc_pipe mul_pipe add_pipe sqrt_pipe cbrt_pipe uart_tx uart_rx uart_tx_rx bus

all: calc_pipe mul_pipe add_pipe sqrt_pipe cbrt_pipe uart_tx uart_rx uart_tx_rx bus

upload:
	$(OPENFGPALOADER) $(BITSTREAM) 

.PHONY: upload
