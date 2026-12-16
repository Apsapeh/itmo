#!/usr/bin/env python3

"""Interactive CLI for the lab 4 board (UART, 115200 8N1).

    ./cli.py write 0x28 256      # write a 32-bit register
    ./cli.py read 0x30           # read a 32-bit register
    ./cli.py calc 256 8678       # lab 2: cbrt(a) + sqrt(b)
    ./cli.py pipe 256 8678       # lab 3: the same on the pipeline
    ./cli.py mux 256 8678 1      # lab 1: result = sel ? b : a

Register map: 0x00 mux, 0x20 calc, 0x40 calc_pipe (CTRL, STATUS, A, B, RESULT).
The port can be set with -p/--port or the FPGA_PORT environment variable.
"""

import argparse
import os
import sys

import test

DEFAULT_PORT = os.environ.get("FPGA_PORT", "/dev/ttyUSB1")


def num(text) -> int:
    return int(text, 0)


def show(addr, value) -> str:
    return f"0x{addr:02X} = 0x{value:08X} ({value})"


def main():
    parser = argparse.ArgumentParser(
        description="Lab 4 board CLI",
        epilog="port: -p PORT or FPGA_PORT, default " + DEFAULT_PORT
    )
    parser.add_argument("-p", "--port", default=DEFAULT_PORT, help="serial port")
    sub = parser.add_subparsers(dest="cmd", required=True)

    # the same option after the command: the default is suppressed, so it does not
    # overwrite the value taken by the main parser
    common = argparse.ArgumentParser(add_help=False)
    common.add_argument("-p", "--port", default=argparse.SUPPRESS, help="serial port")

    p = sub.add_parser("write", parents=[common], help="write a 32-bit register")
    p.add_argument("addr", type=num)
    p.add_argument("value", type=num)

    p = sub.add_parser("read", parents=[common], help="read a 32-bit register")
    p.add_argument("addr", type=num)

    p = sub.add_parser("calc", parents=[common], help="lab 2: cbrt(a) + sqrt(b)")
    p.add_argument("a", type=num)
    p.add_argument("b", type=num)

    p = sub.add_parser("pipe", parents=[common], help="lab 3: cbrt(a) + sqrt(b), pipelined")
    p.add_argument("a", type=num)
    p.add_argument("b", type=num)

    p = sub.add_parser("mux", parents=[common], help="lab 1: result = sel ? b : a")
    p.add_argument("a", type=num)
    p.add_argument("b", type=num)
    p.add_argument("sel", type=num)

    args = parser.parse_args()

    fpga_ser = test.new_fpga_serial(args.port, 115200, 2)
    fpga_ser.reset_input_buffer()

    if args.cmd == "write":
        test.fpga_write(fpga_ser, args.addr, args.value)
        print(f"write {show(args.addr, args.value & 0xFFFFFFFF)}")

    elif args.cmd == "read":
        print(f"read  {show(args.addr, test.fpga_read(fpga_ser, args.addr))}")

    elif args.cmd == "calc":
        print(f"calc  a={args.a} b={args.b} -> {test.run_calc(fpga_ser, args.a, args.b)}")

    elif args.cmd == "pipe":
        print(f"pipe  a={args.a} b={args.b} -> {test.run_calc_pipe(fpga_ser, args.a, args.b)}")

    elif args.cmd == "mux":
        print(f"mux   a={args.a} b={args.b} sel={args.sel} -> {test.run_mux(fpga_ser, args.a, args.b, args.sel)}")

    return 0


if __name__ == "__main__":
    sys.exit(main())
