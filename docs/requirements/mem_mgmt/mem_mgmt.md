# Memory Management Module High-level Requirements

## Key Terms
- RAM: Random Access Memory
- PCU: Parallel Compute Unit

## Cache
- The cache must store x intermediate values for x compute units

[Detailed Requirements](/docs/requirements/mem_mgmt/cache.md)

## Read-only Memory Access Arbitration
- The module must provide fair access to RAM for all compute cores
- The module must return data from the memory within x clock cycles
- The module must accept requests from all PCUs as an input
- The module must return acknowledges to all PCUs as an output
- The module must take a clock as an an input
- The module must include a reset as an input
- The module must include an ack line from the RAM as an input

[Detailed Requirements](/docs/requirements/mem_mgmt/mem_arbt.md)