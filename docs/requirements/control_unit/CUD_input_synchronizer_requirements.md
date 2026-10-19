## 5. Input Synchronizer

### 5.1 Interface

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk_cam | in | 1 | Camera | Camera clock |
| clk_sys | in | 1 | Clock source | Chip clock |
| rst | in | 1 | Reset source | Asynchronous reset |
| cam_data | in | D | Camera | Pixel data |
| cam_valid | in | 1 | Camera | Confirms cam_data is valid this camera cycle |
| cam_full | out | 1 | Camera | FIFO cannot accept data (camera domain) |
| in_data | out | D | Memory | Pixel data in chip clock domain |
| in_valid | out | 1 | FSM | FIFO holds at least one entry (chip domain) |
| in_rd | in | 1 | FSM | FSM reads one entry from the FIFO |

### 5.2 Requirements

| ID | Requirement |
|---|---|
| Synchronizer Requirements-01 | Multi-bit camera data shall cross into the chip clock domain only through an asynchronous FIFO of depth DEPTH (so that no pixel value is improperly sent). |
| Synchronizer Requirements-02 | Single-bit control signals crossing clock domains shall pass through at least 2 flip-flops in the destination domain. (2 flipflops, for the first one to grab the signal, and the second to take it once its stabilized) |
| Synchronizer Requirements-03 | FIFO read and write pointers should be Gray-coded* before crossing clock domains (seems to be recommended online need to confirm this with team). |
| Synchronizer Requirements-04 | When cam_valid is asserted (=1) and cam_full (=0) is deasserted, cam_data shall be written to the FIFO on that clk_cam edge. (Pixel is stored on write pointer, which is moved forward one slot) |
| Synchronizer Requirements-05 | When cam_full is asserted, no data shall be written to the FIFO (should not be sending data when synchronizers storage is full). |
| Synchronizer Requirements-06 | When in_rd is asserted and in_valid is deasserted, the FIFO shall not change state (If FSM tries to read from FIFO, but FIFO does not have a proper value it ignores request). |
| Synchronizer Requirements-07 | Data shall leave the FIFO in the same order it was written. |
| Synchronizer Requirements-08 | When rst is asserted, the FIFO shall be empty: in_valid = 0 and cam_full = 0. (Reset sets FIFO pointers to 0 so FIFO should consider slots as empty) |
