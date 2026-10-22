# Using iverilog

## Setup
1. Go to https://github.com/steveicarus/iverilog/releases and download **Stable version 13.0**. You just need the .zip folder from there. 
2. Unzip the .zip folder in your Linux/Unix environment.
3. Install prerequisites with: `sudo apt install -y autoconf gperf make gcc g++ bison flex`.
4. Run the following commands:
    - `cd iverilog-13_0/iverilog-13_0`
    - `chmod +x configure`
    - `./configure`
    - `make`
    - `make check`
        - If the output is NOT "Hello, World", check that the configure/make did not mess up.
    - `chmod +x mkinstalldir`
    - `sudo make install`
    - `iverilog`
        - If the help menu does not show up, check that the installation did not mess up.

## Usage
You can find a lot of details in the [manual](/docs/iverilog/iverilog_man_13_0.pdf). 