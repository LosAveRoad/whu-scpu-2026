IVERILOG ?= iverilog
VVP ?= vvp
OUT = scpu_sim.vvp

RTL = \
	src/ctrl.v \
	src/EXT.v \
	src/RF.v \
	src/alu.v \
	src/dm.v \
	src/seg7x16.v \
	src/SCPU_TOP.v \
	sim/dist_mem_im_stub.v

.PHONY: sim sim-all sim-jal sim-jalr sim-beq wave clean

sim:
	$(IVERILOG) -Wall -o $(OUT) $(RTL) sim/SCPU_TOP_tb.v
	$(VVP) $(OUT)

sim-all:
	$(IVERILOG) -DTEST_ALL -Wall -o scpu_all.vvp $(RTL) sim/SCPU_TESTALL_tb.v
	$(VVP) scpu_all.vvp

sim-jal:
	$(IVERILOG) -DTEST_JAL -Wall -o scpu_jal.vvp $(RTL) sim/SCPU_JAL_tb.v
	$(VVP) scpu_jal.vvp

sim-jalr:
	$(IVERILOG) -DTEST_JALR -Wall -o scpu_jalr.vvp $(RTL) sim/SCPU_JALR_tb.v
	$(VVP) scpu_jalr.vvp

sim-beq:
	$(IVERILOG) -DTEST_BEQ -Wall -o scpu_beq.vvp $(RTL) sim/SCPU_BEQ_tb.v
	$(VVP) scpu_beq.vvp

clean:
	rm -f $(OUT) scpu_all.vvp scpu_jal.vvp scpu_jalr.vvp scpu_beq.vvp scpu_sim.vcd
