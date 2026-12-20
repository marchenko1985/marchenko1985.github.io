# Retry a RabbitMQ job on another worker before it expires

In this [work queue](https://www.rabbitmq.com/tutorials/tutorial-two-python) experiment, each worker refused one keyword. The [Python 2 sender](send.py.txt) published persistent messages with priority zero and a millisecond expiration calculated from the time left in the local day.

The [worker](worker.py.txt) used `prefetch_count=1`. On failure it published a replacement with a recalculated expiration and an incremented priority, acknowledged the original and slept for ten seconds. In this run the second worker picked up `item 3`. Sleeping gave another worker a chance without guaranteeing which one would receive it.

```text
python send.py 6
[>] Sent 'item 1'
[>] Sent 'item 2'
[>] Sent 'item 3'
[>] Sent 'item 4'
[>] Sent 'item 5'
[>] Sent 'item 6'

python worker.py "item 3"
[*] Waiting for messages. To exit press CTRL+C
[>] Received 'item 1' (try: 1)
[+] Done

[>] Received 'item 3' (try: 1)
[!] Rejected, going to sleep for a while

[>] Received 'item 5' (try: 1)
[+] Done

python worker.py "item 5"
[*] Waiting for messages. To exit press CTRL+C
[>] Received 'item 2' (try: 1)
[+] Done

[>] Received 'item 4' (try: 1)
[+] Done

[>] Received 'item 6' (try: 1)
[+] Done

[>] Received 'item 3' (try: 2)
[+] Done
```

Two details matter when reusing this idea.

- The worker checks `priority >= max_retries - 1` before processing. With `max_retries = 3` it tries priorities 0 and 1, then acknowledges and discards the third delivery. The log says “rejected” even though no broker reject occurs.
- Publishing a replacement and acknowledging the original are separate actions. Use publisher confirms, a dedicated attempt header, a fixed deadline and idempotent processing. Recalculating “end of today” after midnight can accidentally extend a job by a day.
