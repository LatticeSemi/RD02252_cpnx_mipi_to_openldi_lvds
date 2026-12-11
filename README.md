# MIPI DSI/CSI-2 to OpenLDI LVDS Interface Bridge Reference Design

## Introduction
The Lattice Semiconductor MIPI® DSI/CSI-2 to OpenLDI LVDS Interface Bridge reference design for CertusPro™-NX devices takes Display Serial Interface (DSI) or Camera Serial Interface 2 (CSI-2) MIPI data and converts it to OpenLDI format on LVDS. The MIPI RX module is realized by the D-PHY Soft IP, and the LVDS TX module is realized by a soft macro utilizing general DDR modules.

## Features
Key features of the MIPI DSI/CSI-2 to OpenLDI LVDS Interface Bridge reference design include:
- Single DSI input (RGB888) to single or dual-channel LVDS outputs (RGB888).
- Single CSI-2 input (RGB888, RAW8, RAW10, RAW12, or RAW14) to single or dual-channel LVDS outputs (RGB888).
- The RX channel supports one, two, or four lanes with a bandwidth of up to 1.5 Gbps per lane using the RX D-PHY Soft IP.
- Four TX data lanes (RGB888) per TX channel, with a maximum TX bandwidth of 945 Mbps per lane.
- Image cropping option in the case of CSI-2 input.
- Dynamic parameter setting via I2C in the case of CSI-2 input.

The design is configured through `define directives in [synthesis_directives.v](fpga_lfcpnx/radiant/src/rtl/synthesis_directives.v). The default configuration is CSI-2 RAW14 input on four RX lanes to dual-channel RGB888 LVDS output.

The design uses the following Lattice IP cores:
| IP Instance | IP Core                     | Version |
|:------------|:----------------------------|:--------|
| rx_dphy     | CSI-2/DSI D-PHY Receiver    | 2.2.0   |
| byte2pix    | Byte to Pixel Converter     | 1.9.2   |
| tx_lvds     | FPD-Link Transmitter        | 1.9.0   |
| int_gpll    | PLL                         | 1.9.1   |
| int_osc     | OSC                         | 1.4.0   |
| i2c_target  | I2C Target                  | 2.6.0   |

## Getting started
Refer to [FPGA-RD-02252-1-1-CertusPro-NX-MIPI-DSI-CSI-2-to-OpenLDI-LVDS-Interface-Bridge-Reference-Design.pdf](docs/FPGA-RD-02252-1-1-CertusPro-NX-MIPI-DSI-CSI-2-to-OpenLDI-LVDS-Interface-Bridge-Reference-Design.pdf) for more information.

## Project and Executables
| Directory                                                                                          | Description                                                  |
|:---------------------------------------------------------------------------------------------------|:-------------------------------------------------------------|
| [mipi_to_lvds_LFCPNX.rdf](fpga_lfcpnx/radiant/mipi_to_lvds_LFCPNX.rdf)                             | Lattice Radiant project file for reference design            |
| [sim.do](fpga_lfcpnx/sim/questa/sim.do)                                                            | QuestaSim script to simulate the reference design            |
| [rd_mipi_to_lvds_LFCPNX_impl_1.bit](fpga_lfcpnx/precompiled_file/rd_mipi_to_lvds_LFCPNX_impl_1.bit) | Precompiled bit file to run reference design on the hardware |

## File Directory
```
<RD_CPNX_MIPI_TO_OPENLDI_LVDS>
├── docs                                     (Documentation and Reference Design User Guide)
└── fpga_lfcpnx                              (Project files used in this design for device CertusPro-NX)
    ├── precompiled_file                     (Precompiled bitstream for this design)
    ├── radiant                              (Radiant project materials for this design)
    │   └── src
    │       ├── constraints                  (Physical constraints)
    │       ├── ip                           (Radiant IP cores)
    │       └── rtl                          (Reference design RTL source)
    └── sim                                  (Simulation files)
        ├── questa                           (QuestaSim run script)
        └── testbench                        (Testbench and simulation models)
```

## Resources
[Lattice Semiconductor Support Center](https://www.latticesemi.com/support)
