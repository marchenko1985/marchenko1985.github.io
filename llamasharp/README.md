# Run a local GGUF model in C# with LLamaSharp

I reused the GGUF file from the [Qwen experiment](../qwen/README.md) to stream output directly in .NET 10. The [project settings](dependencies.txt) pair LLamaSharp 0.25.0 with its CPU backend at the same version. Put `model.gguf` in the working directory and run `dotnet run`.

```csharp
using LLama;
using LLama.Common;
using LLama.Native;
using LLama.Sampling;
using Microsoft.Extensions.Logging.Abstractions;

// dotnet add package LLamaSharp
// dotnet add package LLamaSharp.Backend.Cpu

// Tick to disable stderr logging from LlamaSharp
NativeLibraryConfig.All.WithLogCallback((level, message) => { });

var modelPath = "model.gguf";

// For Apple Silicon (M1/M2/M3/M4):
// - GpuLayerCount = -1 means offload ALL layers to GPU (Metal), 0 - means CPU only
// - ContextSize = context window (2048 is safe, model supports up to 32768)
// - FlashAttention = true for faster inference on Metal
var parameters = new ModelParams(modelPath)
{
  ContextSize = 2048,           // Can increase up to 32768 if needed
  GpuLayerCount = -1,           // -1 = all layers to GPU (Metal on macOS)
  FlashAttention = true,        // Faster attention on Metal
};

using var model = LLamaWeights.LoadFromFile(parameters);
using var context = model.CreateContext(parameters, NullLogger.Instance);

var executor = new InteractiveExecutor(context, NullLogger.Instance);

var input = "Write a function that calculates the average of two numbers.";

var inferenceParams = new InferenceParams
{
  MaxTokens = 256,
  SamplingPipeline = new DefaultSamplingPipeline
  {
    Temperature = 0.7f,
  },
  AntiPrompts = ["<|im_end|>", "<|endoftext|>"]  // Stop tokens for Qwen
};

await foreach (var token in executor.InferAsync(input, inferenceParams))
{
  Console.Write(token);
}

Console.WriteLine();
```

This worked without an Ollama or MLX server. If generation differs from the CLI, compare the prompt template and sampling settings before converting the weights again. [LLamaSharp](https://github.com/SciSharp/LLamaSharp).
