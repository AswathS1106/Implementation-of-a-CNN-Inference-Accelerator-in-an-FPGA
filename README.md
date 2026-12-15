# CNN Inference Accelerator on FPGA

This Verilog accelerator classifies **16 × 16 grayscale images** as **0**, **1**, or **other**. I trained a small CNN in TensorFlow using MNIST, resizing the original 28 × 28 images and grouping digits 2–9 into the third class.

I built it during my **Practice School I** internship at the Advanced Systems Laboratory (ASL), DRDO, Hyderabad, as part of my electronics degree at BITS Pilani. I wanted to see how much hardware a convolution actually needs and how the choice of arithmetic affects timing.

> **Project status** — The design met its **100 MHz** timing target in Vivado. Testing on a physical FPGA is still pending.

## How it works

```mermaid
flowchart TD
    A["16 × 16 image"] --> B["Line buffer and 3 × 3 window generator"]
    B --> C["Filter 0 · 3 MAC units"]
    B --> D["Filter 1 · 3 MAC units"]
    C --> E["ReLU and max pooling"]
    D --> F["ReLU and max pooling"]
    E --> G["98 features"]
    F --> G
    G --> H["3 fully connected neurons"]
    H --> I["Argmax · 0, 1 or other"]
```

The [line buffer](Complete%20Processor/line_buffer.v) holds three rows of pixels in 128-bit registers. The [window generator](Complete%20Processor/window_gen.v) selects three adjacent pixels from each row. Both filters use the same nine pixels, each with its own set of weights.

A 3 × 3 filter needs nine multiplications per window. In [mac3.v](Complete%20Processor/mac3.v), I used **three multiply-accumulate (MAC) units per filter**, one per row. Each MAC processes one pixel per cycle for three cycles. On the fourth cycle, the controller combines the three partial sums and adds the bias.

| Stage | Output shape | Number format |
| --- | --- | --- |
| Image input | 16 × 16 | 8-bit unsigned |
| 3 × 3 convolution and ReLU | 14 × 14 × 2 | 24-bit signed |
| 2 × 2 max pooling | 7 × 7 × 2 | 24-bit signed |
| Fully connected layer | 3 scores | 44-bit signed |
| Argmax | 1 class ID | 2-bit unsigned |

Weights and biases use **12-bit signed fixed-point** values with 8 fractional bits. For example, a weight of `0.5` is stored as the integer `128`.

## FPGA implementation results

My project partner and I compared two ways to compute a 3 × 3 convolution. The design in this repository corresponds to **Version 1** in our comparison. We used **Vivado 2025.2** with a Xilinx Zynq `xc7z030ffg676-1` target and a 10 ns clock period.

| Metric | Version 1 · 3 MACs per filter | Version 2 · 9 MACs per filter |
| --- | ---: | ---: |
| Look-up tables (LUTs) | 6,967 (8.86%) | 33,491 (42.61%) |
| Registers | 12,656 (8.05%) | 12,770 (8.12%) |
| DSP slices | 16 | 0 |
| Block RAM tiles | 1.5 | 0 |
| Worst setup slack at 100 MHz | **+2.083 ns** | −9.142 ns |

The biggest lesson for me was that doing more work in one cycle can make the clock target harder to meet. Version 2 computed all nine products and their sum in one combinational stage. Version 1 spread the work across cycles and met timing with **2.083 ns to spare**. The designs also used different bit widths and FPGA resources, so the MAC count alone cannot explain the difference.

## Run the simulation

You only need **Icarus Verilog** to run the testbench. The image, trained parameters and expected outputs are included in [mem_files](Complete%20Processor/mem_files/), so you can skip training.

```bash
git clone https://github.com/AswathS1106/Implementation-of-a-CNN-Inference-Accelerator-in-an-FPGA.git cnn-fpga
cd "cnn-fpga/Complete Processor"
iverilog -g2012 -s system_verification_tb -o cnn_sim.vvp system_verification_tb.v
vvp cnn_sim.vvp
```

Keep the working directory set to `Complete Processor` for compilation and simulation. The [testbench](Complete%20Processor/system_verification_tb.v) includes the Verilog modules directly and uses relative paths to load the memory files.

### What to check

1. For **each filter**, look for zero mismatches across 196 convolution values, 196 ReLU values and 49 pooled values.
2. Check that all three neuron outputs are reported as valid. The testbench prints its success banner before it checks the neurons.
3. To inspect the prediction, open the waveform in GTKWave and read `arg_max_0.img_class` when `arg_max_0.class_valid` goes high.

```bash
gtkwave system_verification.vcd
```

For the bundled image, the three `neuron*_expected.mem` files give these **expected scores**.

| Class | 0 | 1 | Other |
| --- | ---: | ---: | ---: |
| Signed score | −104,574,983 | −122,845,015 | 85,941,334 |

The third score is the largest, so the expected class ID is `2`. This means **other**, which covers any digit from 2 through 9.

## Training and verification data

The [Python script](my_cnn_traing_ver_2.py) trains the CNN, quantizes the parameters and generates reference values for each layer. I verified the blocks individually before connecting them. The MAC matched the Python reference on **50 random 3 × 3 windows**, and ReLU passed **100 signed test inputs**.

To retrain, run the following from the repository root with Python, TensorFlow and NumPy installed. The separate working directory keeps the script from overwriting the existing exports.

```bash
mkdir -p training_run
cd training_run
python3 ../my_cnn_traing_ver_2.py
```

The testbench reads `Complete Processor/mem_files/`. The [separate Python export](hardware_verification_files/verification/verification_manifest.txt) contains different reference scores. When changing models, update the weights, biases, input image and expected outputs together.

## Next steps

- Measure latency and power on the FPGA, then compare inference time with the Python model on a CPU.
- Make the image size and number of filters configurable across the full pipeline.

## License

This project is licensed under [CERN-OHL-W-2.0](LICENSE).
