# List Linux processes by resident memory

On Linux with procps, sort by descending RSS. The first line is a header, so `head` shows nine processes by default.

```bash
ps axo user,pid,%mem,rss,cmd --sort -rss | head
```

RSS is in KiB. Shared pages can count toward several processes. Avoid publishing raw command lines because they may include credentials.
