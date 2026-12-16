#!/usr/bin/env python3

import serial
import sys
import random

# PC <-> FPGA protocol:
#   write:  0x01 ADDR D0 D1 D2 D3   - 6 bytes, no answer
#   read:   0x02 ADDR               - 2 bytes, answer: D0 D1 D2 D3 (little-endian)
CMD_WRITE  = 0x01
CMD_READ   = 0x02
ANSWER_LEN = 4

# Register map: addr[7:5] - device, addr[4:2] - register
MUX_CTRL,  MUX_A,  MUX_B,  MUX_SEL,  MUX_RESULT  = 0x00, 0x04, 0x08, 0x0C, 0x10
CALC_CTRL, CALC_STATUS, CALC_A, CALC_B, CALC_RESULT = 0x20, 0x24, 0x28, 0x2C, 0x30
PIPE_CTRL, PIPE_STATUS, PIPE_A, PIPE_B, PIPE_RESULT = 0x40, 0x44, 0x48, 0x4C, 0x50

STATUS_DONE = 0x1
STATUS_BUSY = 0x2
POLL_LIMIT  = 1000


# External functions
def new_fpga_serial(dev, baud, timeout=2):
    return serial.Serial(dev, baud, timeout=timeout)


def fpga_write(fpga_ser, addr, value):
    frame = bytes([CMD_WRITE, addr & 0xFF]) + (value & 0xFFFFFFFF).to_bytes(4, 'little')
    fpga_ser.write(frame)


def fpga_read(fpga_ser, addr) -> int:
    fpga_ser.reset_input_buffer()
    fpga_ser.write(bytes([CMD_READ, addr & 0xFF]))

    answer = fpga_ser.read(ANSWER_LEN)
    if len(answer) != ANSWER_LEN:
        raise TimeoutError(f"no answer from addr 0x{addr:02X}")

    return int.from_bytes(answer, 'little')


def run_mux(fpga_ser, a, b, sel) -> int:
    fpga_write(fpga_ser, MUX_A, a)
    fpga_write(fpga_ser, MUX_B, b)
    fpga_write(fpga_ser, MUX_SEL, int(sel))
    fpga_write(fpga_ser, MUX_CTRL, 1)

    return fpga_read(fpga_ser, MUX_RESULT)


def _run_calc(fpga_ser, a, b, regs) -> int:
    ctrl, status, reg_a, reg_b, result = regs

    fpga_write(fpga_ser, reg_a, a)
    fpga_write(fpga_ser, reg_b, b)
    fpga_write(fpga_ser, ctrl, 1)

    for _ in range(POLL_LIMIT):
        if fpga_read(fpga_ser, status) & STATUS_DONE:
            return fpga_read(fpga_ser, result)

    raise TimeoutError("calculation is not finished")


def run_calc(fpga_ser, a, b) -> int:
    return _run_calc(fpga_ser, a, b, (CALC_CTRL, CALC_STATUS, CALC_A, CALC_B, CALC_RESULT))


def run_calc_pipe(fpga_ser, a, b) -> int:
    return _run_calc(fpga_ser, a, b, (PIPE_CTRL, PIPE_STATUS, PIPE_A, PIPE_B, PIPE_RESULT))


def expected_calc(a, b) -> int:
    return (int(a ** (1/3) + 1.0e-9) + int(b ** (1/2))) % 65536


# Internal CLI test
def check(name, expected, got) -> tuple[int, int]:
    if expected != got:
        print(f"FAILED {name}: expected={expected}  got={got}")
        return 0, 1
    return 1, 0


def main():
    random.seed(131)
    fpga_ser = new_fpga_serial(sys.argv[1], 115200, 2)
    fpga_ser.reset_input_buffer()

    n_vectors = 16
    if len(sys.argv) >= 3:
        n_vectors = int(sys.argv[2])

    passed = 0
    failed = 0

    # lab 1: mux
    for i in range(n_vectors):
        a   = random.randrange(65536)
        b   = random.randrange(65536)
        sel = random.randrange(2)

        expected = b if sel else a
        got      = run_mux(fpga_ser, a, b, sel)

        p, f = check(f"mux #{i} (a={a}, b={b}, sel={sel})", expected, got)
        passed += p
        failed += f

    # lab 2 and lab 3: calc / calc_pipe
    for name, run in (("calc", run_calc), ("calc_pipe", run_calc_pipe)):
        for i in range(n_vectors):
            a = random.randrange(65536)
            b = random.randrange(65536)

            got = run(fpga_ser, a, b)

            p, f = check(f"{name} #{i} (a={a}, b={b})", expected_calc(a, b), got)
            passed += p
            failed += f

    print(f"PASSED={passed}  FAILED={failed}")
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
