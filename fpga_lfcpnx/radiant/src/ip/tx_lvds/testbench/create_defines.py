# =============================================================================
# >>>>>>>>>>>>>>>>>>>>>>>>> COPYRIGHT NOTICE <<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<
# -----------------------------------------------------------------------------
#   Copyright (c) 2018 by Lattice Semiconductor Corporation
#   ALL RIGHTS RESERVED
# -----------------------------------------------------------------------------
#
#   Permission:
#
#      Lattice SG Pte. Ltd. grants permission to use this code
#      pursuant to the terms of the Lattice Reference Design License Agreement.
#
#
#   Disclaimer:
#
#      This VHDL or Verilog source code is intended as a design reference
#      which illustrates how these types of functions can be implemented.
#      It is the user's responsibility to verify their design for
#      consistency and functionality through the use of formal
#      verification methods.  Lattice provides no warranty
#      regarding the use or functionality of this code.
#
# ------------------------------------------------------------------------------
#
#                  Lattice SG Pte. Ltd.
#                  101 Thomson Road, United Square #07-02
#                  Singapore 307591
#
#
#                  TEL: 1-800-Lattice (USA and Canada)
#                       +65-6631-2000 (Singapore)
#                       +1-503-268-8001 (other locations)
#
#                  web: http://www.latticesemi.com/
#                  email: techsupport@latticesemi.com
#
# ------------------------------------------------------------------------------
#
# ==============================================================================
#                         FILE DETAILS
# Project               : LIFCL
# File                  : create_defines.py
# Title                 :
# Dependencies          : 1.
#                       : 2.
# Description           :
# ==============================================================================
#                        REVISION HISTORY
# Version               : 1.0.0
# Author(s)             :
# Mod. Date             :
# Changes Made          : Initial release.
# ==============================================================================

import os
import math

def create_defines():
    line = f_params.readline()
    defines_file.write("`ifndef fpdlink_params \n`define fpdlink_params\n\n")
    while line:
        line_rep = line.replace(";\n","")
        a = line_rep.split(" ")
        if (a[1] == 'AXI4S'):
            if (a[3] == '"LEGACY"'):
                create_defines.axis = "legacy"
            elif (a[3] == '"UVSI"'):
                create_defines.axis = "uvsi"
            else:
                create_defines.axis = "off"
        line = f_params.readline()

f_params           = open('testbench/dut_params.v', 'r')
defines_file       = open('testbench/dut_defines.v', 'w')
create_defines()
if (create_defines.axis=="legacy"):
    defines_file.write("`define    AXI4S_LEGACY_ENABLED\n") 
elif(create_defines.axis=="uvsi"):
    defines_file.write("`define    UVSI_ENABLED\n") 
defines_file.write("\n`endif")
defines_file.close()

