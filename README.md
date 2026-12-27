# Local image generation — SD Turbo

This repository contains the launchers, not the downloaded model or executables. Put the model in `models/` and unpack the Windows runtime (including its DLLs) in `runtime/`, using the links below, before running a launcher.

For a graphical interface, double-click `Open Image Studio.cmd`. Enter a description, optionally change the size, steps, seed, or device, and select **Generate image**. The result appears in the window and is saved in `outputs`.

## Command-line launcher

Double-click `Generate.cmd`. Press Enter for **Quick** mode or enter `2` for **Advanced**, then describe your image. Finished PNGs go into `outputs`. The model and runtime are stored here; no USB drive, account, or internet connection is needed.

Quick mode uses 512×512, eight steps, CFG 1, and Radeon graphics via Vulkan. The first test took about 39 seconds; see `outputs/test.png`.

Advanced mode lets you change width and height, steps, CFG (prompt guidance), sampler, scheduler, seed, GPU/CPU, and low-memory decoding. Press Enter to keep each default. Use a fixed seed to compare settings with the same starting noise. SD Turbo is tuned for 512×512 and few steps: higher values can take longer without improving quality. If Vulkan fails, select `cpu` in Advanced mode or run `.\Generate.cmd cpu` to default to CPU.

- Model: `models/sd_turbo-f16-q8_0.gguf`, from [Green-Sky/SD-Turbo-GGUF](https://huggingface.co/Green-Sky/SD-Turbo-GGUF).
- Runtime: `runtime/sd-cli.exe`, from [stable-diffusion.cpp](https://github.com/leejet/stable-diffusion.cpp), Windows x64 Vulkan build `532d2c1`.
