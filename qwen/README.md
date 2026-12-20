# Fine-tune Qwen2.5-Coder on an M1 MacBook Air and export to GGUF

I wanted TypeScript without Markdown fences or explanations. I trained a LoRA adapter with MLX and kept the system prompt during testing. Output could still drift without it. This experiment did not establish a minimum dataset size or guarantee valid TypeScript.

## Test the adapter first

The [sample generator](generate.ts) calls the OpenAI Responses API with `OPENAI_API_KEY` and can incur charges. It shuffles roughly a hundred examples and writes an 80/20 split to `train.jsonl` and `valid.jsonl`. Inspect the generated answers before training. Each line contains one conversation.

```json
{
  "messages": [
    { "role": "system", "content": "system prompt goes here" },
    { "role": "user", "content": "write me a function to add two numbers" },
    { "role": "assistant", "content": "expected output goes here" }
  ]
}
```

I trained eight layers for 100 iterations. Test the same held-out prompts with and without the adapter before spending time on export.

```bash
brew install mlx-lm
```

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

```bash
mlx_lm.generate \
    --model "Qwen/Qwen2.5-Coder-0.5B-Instruct" \
    --adapter-path ./adapters \
    --system-prompt "You are a TypeScript code generator. Output only valid TypeScript code, no markdown, no explanations." \
    --prompt "Create a function that calculates the average of two numbers"
```

## Find the failing conversion

Direct export with `mlx_lm.fuse --export-gguf` failed with `ValueError: Model type qwen2 not supported for GGUF conversion.` I fused the adapter into the base weights first.

```bash
mlx_lm.fuse \
  --model "Qwen/Qwen2.5-Coder-0.5B-Instruct" \
  --adapter-path ./adapters \
  --save-path ./fused
```

The first llama.cpp conversion did not produce a usable result in my setup. I copied the model directory to keep the tokenizer and configuration, then rewrote the single weights file as FP16 using `convert.py`. This changes precision. I did not isolate whether dtype, metadata or the converter version was decisive.

```python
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

```bash
python3 -m venv venv
source venv/bin/activate
pip install mlx numpy safetensors torch transformers sentencepiece
```

```bash
cp -r fused fused_standard
python convert.py
```

The Homebrew converter then raised `ModuleNotFoundError: No module named 'gguf'`. I used the converter from a llama.cpp checkout so it could find the matching Python package.

```bash
git clone https://github.com/ggml-org/llama.cpp
python llama.cpp/convert_hf_to_gguf.py ./fused_standard --outtype f16 --outfile model.gguf
```

```bash
llama-cli -m model.gguf --system-prompt "You are a TypeScript code generator. Output only valid TypeScript code, no markdown, no explanations." --prompt "Create a function that calculates the average of two numbers" -n 100 --no-conversation
```

## Import into Ollama

```bash
echo "FROM ./model.gguf" > Modelfile
ollama create typescript-coder -f Modelfile
```

```bash
ollama run typescript-coder "Create a function that calculates the average of two numbers"
```

The minimal Modelfile only names the weights. Compare equivalent system prompts and chat templates before attributing output differences to training. The same file also worked [inside a .NET process](../llamasharp/README.md). [Original generator settings](dependencies.txt).
