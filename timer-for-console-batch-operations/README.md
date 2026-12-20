# Estimate time remaining in a PHP console batch

Call `tick()` after finishing an item. Divide elapsed time by completed items, then multiply by the number left. My original demonstration slept after printing progress, so it counted the first item before doing any work.

![Original console progress with count, percent and estimated time](14.png)

This shorter version uses the monotonic timer available since PHP 7.3. It prints average seconds per item and time remaining. Hours can exceed 24.

```php
class Timer {
    private $total;
    private $start;
    private $done = 0;

    public function __construct(int $total) {
        if ($total < 1) throw new InvalidArgumentException('Expected at least one item');
        $this->total = $total;
        $this->start = hrtime(true);
    }

    public function tick(): string {
        if ($this->done >= $this->total) throw new LogicException('Batch complete');
        $this->done++;
        $avg = (hrtime(true) - $this->start) / 1e9 / $this->done;
        $left = (int) round($avg * ($this->total - $this->done));
        return sprintf('[%d/%d] [%3d%%] [%.2fs/item, %d:%02d:%02d left]',
            $this->done, $this->total, floor(100 * $this->done / $this->total),
            $avg, intdiv($left, 3600), intdiv($left, 60) % 60, $left % 60);
    }
}

$timer = new Timer(100);
for ($i = 0; $i < 100; $i++) {
    sleep(rand(1, 2)); // Stand-in for the work
    echo $timer->tick(), PHP_EOL;
}
```

The estimate assumes the remaining items cost roughly as much as the completed ones. A batch sorted by file size will violate that assumption.
