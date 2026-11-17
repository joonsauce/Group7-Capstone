# Using the testbench

## Running existing testbenches
1. Seutp the workspace by running `workspace_setup.sh`
	- This will set the env_variable REPO_ROOT to the Group7-Capstone directory
2. Find the simulation you want to run in `$REPO_ROOT/scripts`
3. Run the `.sh` file associated with the sim, ie. `source sim_and2.sh`

## Writing your own testbench
This is the testbench directory structure. 

```text
tb/
|--- block_level/
|--- drivers/
|--- inc/
|--- tests/
|--- tb_top.sv
```

| directory | description |
|-----------|-------------|
| `block_level/` | Contains sub-directories containing top-level TB for each block. |
| `drivers/` | Contains SystemVerilog classes that drive the ports of the DUT. |
| `inc/` | Contains macros that the TB uses. |


## Updating the scripts

This is the scripts directory structure.

```text
scripts/
|--- block_level/
	|--- modules/
	|--- std_cells/
        |--- and2.f
		|--- sim_and2.sh
|--- top_level/
```

The `.f` files list the files to include in compilation. The `.sh` files are used to run the simulations.
