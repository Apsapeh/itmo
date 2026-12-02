IVERILOG       := iverilog -g2012
VVP            := vvp
OPENFGPALOADER := openFPGALoader -b tangprimer20k
BUILD_DIR      := impl

BITSTREAM      := impl/pnr/lab2.fs

calc:
	$(call run_test,calc,src/calc.sv src/mul.sv src/add.sv src/half_adder.sv src/full_adder.sv src/sqrt.sv src/cbrt.sv)

mul_pipe:
	$(call run_test,mul_pipe,src/mul_pipe.sv)

add_pipe:
	$(call run_test,add_pipe,src/add_pipe.sv src/half_adder.sv src/full_adder.sv)

sqrt_pipe:
	$(call run_test,sqrt_pipe,src/sqrt_pipe.sv)

cbrt:
	$(call run_test,cbrt,src/cbrt.sv src/mul.sv)

uart_tx:
	$(call run_test,uart_tx,src/uart_tx.sv)

uart_rx:
	$(call run_test,uart_rx,src/uart_rx.sv)

uart_tx_rx:
	$(call run_test,uart_tx_rx,src/uart_rx.sv src/uart_tx.sv)

define run_test
	@mkdir -p $(BUILD_DIR)
	@echo "=== Building $(1) ==="
	$(IVERILOG) -o $(BUILD_DIR)/$(1) $(2) tb/$(1)_tb.sv
	@echo "\n=== Running $(1) ==="
	@cd $(BUILD_DIR) && $(VVP) $(1)
endef

.PHONY: mul_pipe add_pipe sqrt_pipe cbrt uart_tx uart_rx uart_tx_rx

all: calc mul_pipe add_pipe sqrt_pipe uart_tx uart_rx uart_tx_rx cbrt

upload:
	$(OPENFGPALOADER) $(BITSTREAM) 

.PHONY: upload
