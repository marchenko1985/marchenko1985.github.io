# Comparing a C# loop with Parallel.For

The original experiment ran almost ten million iterations, each taking the same square root 50 times. The result was never consumed. An optimizer could remove work, and printing wall-clock timestamps gave little information about elapsed time.

This smaller version keeps the same comparison. Each iteration has its own output slot, and each square root depends on the previous result. Run this in a console project in Release mode.

```csharp
using System;
using System.Diagnostics;
using System.Linq;
using System.Threading.Tasks;

class Program
{
    static double Work(int i)
    {
        double x = i;
        for (int j = 0; j < 50; j++)
            x = Math.Sqrt(i + x);
        return x;
    }

    static void Main()
    {
        const int count = 1000000;
        var serial = new double[count];
        var parallel = new double[count];
        var timer = Stopwatch.StartNew();
        for (int i = 0; i < count; i++)
            serial[i] = Work(i);
        timer.Stop();
        Console.WriteLine("Serial: " + timer.Elapsed);

        timer.Restart();
        Parallel.For(0, count, i => parallel[i] = Work(i));
        timer.Stop();
        Console.WriteLine("Parallel: " + timer.Elapsed);
        Console.WriteLine("Equal: " + serial.SequenceEqual(parallel));
    }
}
```

The upper bound is exclusive in both loops. `Parallel.For` waits for completion, so the comparison is safe after it returns. Appending to a shared `StringBuilder` inside the parallel loop would introduce a race.

No original timings survived. Warm up both paths, repeat with the order reversed and vary the work per iteration before drawing a conclusion about scheduling overhead.
