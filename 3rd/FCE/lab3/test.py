#!/usr/bin/env python3

import serial
import struct
import sys
import random
import array
import time

# External functions
def new_fpga_serial(dev, baud, timeout=2):
    return serial.Serial(dev, baud, timeout=timeout)

def uart_fpga(a_arr, b_arr, fpga_ser) -> tuple[list[int], int]:
    buf = array.array('H', bytes(256 * 4))
    buf[0::2] = array.array('H', a_arr)
    buf[1::2] = array.array('H', b_arr)
    fpga_ser.write(buf.tobytes())

    resp = fpga_ser.read(256 * 2 + 2)
    res = []
    for i in range(256):
        a = int.from_bytes(resp[i*2 : i*2 + 2], 'little')
        res.append(a)
    delay = int.from_bytes(resp[-2:], 'little')
    return (res, delay) 


# Internal CLI test
def main():
    random.seed(131)
    fpga_ser = new_fpga_serial(sys.argv[1], 115200, 2)
    fpga_ser.reset_input_buffer()

    max_iter = 999999999999
    if len(sys.argv) >= 3:
        max_iter = int(sys.argv[2])

    passed = 0
    failed = 0
    delays = {}
    for i in range(int(115200 / (10 * 6) / 256 * 10)): # ~10 sec
        a_arr = [random.randrange(65536) for _ in range(256)]
        b_arr = [random.randrange(65536) for _ in range(256)]
        p, f, d  = test(a_arr, b_arr, fpga_ser)

        passed += p
        failed += f
        d -= 4          # It's system delay. See src/top.sv for more information
        delays[d] = delays.get(d, 0) + 1

        if i == (max_iter - 1):
            break
   
    # test_vec = (
    #         (0, 0),
    #         (0, 65535),
    #         (65535, 0),
    #         (65535, 65535),
    #         (65535, 1),
    #         (1, 65535),
    # )

    # for v in test_vec:
    #     passed, failed = test(v[0], v[1], fpga_ser, passed, failed)
        
    print(f"PASSED={passed}  FAILED={failed}")
    print("Delays:")
    for k in delays.keys():
        print(f"\t{k}: {delays[k]}")

def test(a_arr, b_arr, fpga_ser) -> tuple[int, int, int]:
    resp, delay = uart_fpga(a_arr, b_arr, fpga_ser)

    passed = 0
    failed = 0
    for i in range(256):
        a = a_arr[i]
        b = b_arr[i]
        expected = (int(a ** (1/3) + 1.0e-9) + int(b ** (1/2))) % 65536
        got = resp[i]
    
        if expected != got:
            print(f"FAILED: a={a}  b={b}  expected={expected}  got={got}")
            failed += 1
        else:
            passed += 1
    return passed, failed, delay

if __name__ == "__main__":
    main()
