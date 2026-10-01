# Object Detection, Classification & Tracking Module Requirements

This module turns the raw output tensor from inference into labelled, tracked bounding boxes and draws them onto the outgoing video stream.

## Resource budget (upper limits, pending board choice)
- Flip-flops: ≤ 4,000
- LUTs: ≤ 6,000
- DSP slices: ≤ 10
- Block RAM: ≤ 6 BRAM18 (3 BRAM36)

## Clocks
- The module shall meet timing at the pixel clock: 74.25 MHz for 720p60, or 25.175 MHz for 640×480 @ 60 Hz.
- The module shall meet timing at the inference clock (frequency TBD).