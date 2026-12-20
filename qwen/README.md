# Fine-Tune Qwen2.5-Coder for TypeScript-Only Output on Macbook Air M1

Here is my journey of attempts to fine tune model locally on macbook air

First of all, important thing to understand - fine tuning is about teaching model of desired output format - not learning something new

In this example, we are going to give it a try and fine tune Qwen model so it will always output typescript only code, no javascript leakage, no markdown, no explanations

## Trainging Data Samples

Technically, fine tuning is quite easy and simple

We need to prepare samples dataset first which will contain user prompts and generated response aka:

```json
{
  "messages": [
    { "role": "system", "content": "system prompt goes here" },
    { "role": "user", "content": "write me a function to add two numbers" },
    { "role": "assistant", "content": "expected output goes here" }
  ]
}
```

For more or less adequate results we need at minimum ~500 such samples, the more is better

Obviously we won't create this manually so let's utilize GPT

[Full example `generate.ts`](generate.ts)

This script will prepare something around one hundred of such samples, shufle them and store results in `train.jsonl` and `valid.jsonl`

Bot files contains json lines, where each line is an sample as described above.

## MLX LM Fine Tune Qwen

After data samples are prepared we are ready for fine tuning

On Mac we do not have CUDA but there is [mlx-lm](https://github.com/ml-explore/mlx-lm)

To avoid seven rounds of hell with python and its dependencies we can simply

```bash
brew install mlx-lm
```

From what i understand mlx-lm is like simplified ollama, we can use it not only for fine tuning but to inference as well

Here is quick example, let's fine tune model with our examples

```bash
mlx_lm.lora \
    --model "Qwen/Qwen2.5-Coder-0.5B-Instruct" \
    --train \
    --data . \
    --adapter-path ./adapters \
    --batch-size 2 \
    --num-layers 8 \
    --iters 100
```

Where:

- `--model "Qwen/Qwen2.5-Coder-0.5B-Instruct"` base model that will be fine tuned, note that we using models from Hugging Face not Ollama
- `--data .` - path to directory with `train.jsonl` and `valid.jsonl` files
- `--adapter-path ./adapters` - path to directory where mlx should store results of fine tune
- `--batch-size 1` - samples per training step. Higher - faster but more RAM. Ideally will be somewhere between 2 and 4
- `--num-layers 2` - number of layers to apply LoRA. More - better quality but more RAM. Ideally will be somewhere between 8 and 16
- `--iters 10` - training iterations. More - better learning but takes longer. Should be between 500 and 1000

> Note: by intent in sample we are using such small values, just to prove it works without us waiting forever for training to complete.

Now, when our model is fine tuned we can test it like so:

```bash
mlx_lm.generate \
    --model "Qwen/Qwen2.5-Coder-0.5B-Instruct" \
    --adapter-path ./adapters \
    --system-prompt "You are a TypeScript code generator. Output only valid TypeScript code, no markdown, no explanations." \
    --prompt "Create a function that calculates the average of two numbers"
```

> Note: here we are still passing prompt - without it model still may output whatever else, for model to trully output only typescript we need more training samples and do real full fine tune step, after which it should be possible to remove systemp prompt and expect desired output, without us asking model to respond with typescript.

With this in place we have our short iteration loop in place and can play with samples until we are fine with results.

## Ollama

Technically we may stop after previous steps, but in my case i wanted to run this model in Ollama which leads to never ending issues and problems

If we are training llama, mistrel, etc everything works out of the box, as easy as

[import fine tuned adapter](https://docs.ollama.com/import#importing-a-fine-tuned-adapter-from-safetensors-weights)

But in our case we are dealing with unsupported model - which leads us to never ending problems and issues

We need to use MLX Fuse to export our model

Then, we are going to use llama.cpp to convert it to GGUF

And only then we will be able to create Ollama model from it

And each step may broke everything so we gonna need to verify results after every step

## MLX Fuse

From my understanding fuse is a way to expoport model internals into folder

Ideally if we are working with supported models we can simply run

```bash
mlx_lm.fuse \
  --model "Qwen/Qwen2.5-Coder-0.5B-Instruct" \
  --adapter-path ./adapters \
  --export-gguf \
  --gguf-path ./model.gguf
```

But it will fail with error: `ValueError: Model type qwen2 not supported for GGUF conversion.`

So, we should use:

```bash
mlx_lm.fuse \
  --model "Qwen/Qwen2.5-Coder-0.5B-Instruct" \
  --adapter-path ./adapters \
  --save-path ./fused
```

## llama.cpp

Now, we want convert our fused model into gguf, and to do it we are going to use `llama.cpp` which can be installed like so:

```bash
brew install llama.cpp
```

it has bunch of helpers, and one of them is a pythong script to perform conversion

```bash
/opt/homebrew/Cellar/llama.cpp/7310/bin/convert_hf_to_gguf.py /Users/mac/Desktop/finetun/fused --outtype f16 --outfile model.gguf
```

BUT, there is a catch, now, if we will try to test our model like so:

```bash
llama-cli -m model.gguf --system-prompt "You are a TypeScript code generator. Output only valid TypeScript code, no markdown, no explanations." --prompt "Create a function that calculates the average of two numbers" -n 100 --no-conversation
```

it will produce garbage, literally garbage, not even close to code at all, not talking about typescript

That's becuase of mlx format which is not supported by llama.cpp, so still we need to perform one more conversion before proceeding

`convert.py`

```py
#!/usr/bin/env python3
import os
import mlx.core as mx
import numpy as np
from safetensors.numpy import save_file

weights = mx.load("./fused/model.safetensors")

print(f"Converting {len(weights)} tensors...")
np_weights = {}
for k, v in weights.items():
    arr = np.array(v.astype(mx.float32))
    np_weights[k] = arr.astype(np.float16)

os.makedirs("./fused_standard", exist_ok=True)
save_file(np_weights, "./fused_standard/model.safetensors")
print("Done!")
```

if you take closer look - all we are doing is changing type from float 32 to float 16

Note: as for dependencies we need something like:

```bash
python3 -m venv venv
source venv/bin/activate
pip install mlx numpy safetensors torch transformers sentencepiece
```

So it is unavoidable to do everything without python.

At the very end we need to do following:

```bash
cp -r fused fused_standard
python convert.py
```

fused standard will have same files, except `model.safetensors` where we are changing types

Now, we can run converter once again

```bash
/opt/homebrew/Cellar/llama.cpp/7310/bin/convert_hf_to_gguf.py /Users/mac/Desktop/finetun/fused_standard --outtype f16 --outfile model.gguf
```

and still it wont work: `ModuleNotFoundError: No module named 'gguf'`

thankfully opus was able to figure out workaround, we are going to clone llama cpp repo and install gguf that was only one possible way for make things working

```bash
git clone https://github.com/ggml-org/llama.cpp
python llama.cpp/convert_hf_to_gguf.py /Users/mac/Desktop/finetun/fused_standard --outtype f16 --outfile model.gguf
```

and test it

```bash
llama-cli -m model.gguf --system-prompt "You are a TypeScript code generator. Output only valid TypeScript code, no markdown, no explanations." --prompt "Create a function that calculates the average of two numbers" -n 100 --no-conversation
```

And it generates something meaningfull

## Ollama

Now, when we have gguf we can play with ollama, actually it is quite easy and simple

we need to create model like so:

```bash
echo "FROM ./model.gguf" > Modelfile
ollama create typescript-coder -f Modelfile
```

And finally:

```bash
ollama run typescript-coder "Create a function that calculates the average of two numbers"
```

### Why is Python required for conversion?

**Short answer**: MLX uses a proprietary safetensors format that only MLX can read.

MLX saves model weights with `{"format": "mlx"}` metadata in the safetensors file. This format:

- Cannot be read by the standard `safetensors` library
- Cannot be read by llama.cpp's `convert_hf_to_gguf.py`
- Can only be loaded using `mlx.core.mx.load()`

Additionally, `mlx_lm.fuse --export-gguf` exists but only supports llama/mixtral/mistral models, **not Qwen2**.

The 17-line `convert.py` script is the minimal solution: it loads weights via MLX, converts to numpy, and saves with the standard safetensors library.

[Original dependencies and project settings](dependencies.txt)
