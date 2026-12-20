# Train FANN on logic gates and 10×10 rectangle patterns in C#

I tried two small classification tasks with [FANN](https://github.com/libfann/fann) and the old [.NET wrapper](http://code.google.com/p/fanndotnetwrapper/). The [C# experiment](experiment.cs) and [console output](output.txt) preserve a mistake in the first test. What I called XOR was actually **NOR**.

## Check the labels before tuning the network

In `xor.create_training_file`, the header `4 2 1` means four training samples, two inputs and one output. Each input row is followed by its target. The generated targets match the printed results after rounding.

| Inputs | Target and observed output | XOR target |
| --- | --- | --- |
| 0 0 | 1 | 0 |
| 0 1 | 0 | 1 |
| 1 0 | 0 | 1 |
| 1 1 | 0 | 0 |

To run the intended XOR experiment, change the target rows to the last column and train with fresh filenames. The program reuses `xor.net` if present and only creates `xor.data` if missing. Changing the generator alone can leave both the old model and its labels in use. I haven’t rerun FANN with corrected labels.

## Recognize a rectangle

The second network had 100 inputs, 300 hidden units and one output. I flattened the 10×10 array in the same order during training and inference. Each of 1,000 iterations wrote five samples to `box.data`.

- Two generated rectangle outlines were labeled 1.
- An outline with pixels removed, one with pixels added and a random grid were labeled 0.

The saved run labeled the two clean outlines `IS box` and the three other probes `NOT box`. That’s five examples, not an accuracy estimate. The test rounded the output to one decimal and required it to equal 1. A noisy example can also be mislabeled if the random edits happen to leave the shape intact.

Both networks used symmetric sigmoid activations and a 1,000-epoch cap. I also noted [FANNTool](http://code.google.com/p/fanntool/) as a way to explore network parameters.

## PHP installation attempt

I saved the [PECL example](pecl-example.txt) separately. On Linux the FANN 0.1.1 build needed development headers before `phpize` and `./configure`. I tried `libfann-dev` and `libfann1-dev`. After `make install` I saw this message.

```text
Installing shared extensions:     /usr/lib/php5/20090626+lfs/
```

I didn’t get the PHP extension working. The installation path only shows where the build placed the module. My note used `fann_extension=` in the Apache PHP configuration, whereas normal PHP extension loading uses `extension=`. I didn’t verify whether that accounted for the failure.
