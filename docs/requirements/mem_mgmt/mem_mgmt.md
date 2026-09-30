# Memory Management Module High-level Requirements

## Key Terms
- RAM: Random Access Memory
- FIFO: First-in-first-out
- PCU: Parallel Compute Unit

## Cache
- When the reset is asserted, all internal flops must reset to 0.
- The cache must store x intermediate values for x compute units
- When the cache write enable is asserted, the data must be written to the cache in 2 clock cycle.
- When the cache read enable is asserted, the data must be available in 2 clock cycles.
- When the cache read enable is asserted, the contents from the address location must driven 0.

[Detailed Requirements](/docs/requirements/mem_mgmt/cache.md)

## Read-only Memory Access Arbitration
- When the reset is asserted, all flops must reset to 0.
- When the reset is asserted, the write enable must be set to 0.
- When the reset is asseretd, the read enable must be set to 0. 
- The module must provide fair access to RAM for all compute cores
- The module must return data from the memory within x clock cycles
- The module must accept requests from all PCUs as an input
- The module must return acknowledges to all PCUs as an output
- The module must take a clock as an an input
- The module must include a reset as an input
- The module must include an ack line from the RAM as an input
- The module must use round robin arbitration algorithms

[Detailed Requirements](/docs/requirements/mem_mgmt/mem_arbt.md)