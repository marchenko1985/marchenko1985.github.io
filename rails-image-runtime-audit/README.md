# What a Rails image still needs after the assets are built

I nearly put all of Node in the build stage. Server-side rendering was disabled and the browser assets were already compiled. Then I followed a PDF request. Rails called Grover, which launched Node, Puppeteer and Chromium. Removing Node would have broken a feature that had nothing to do with serving JavaScript.

## Check which executable actually runs

The production image measured 2.37 GB of compressed content on ARM64. I used directory sizes inside the image to choose what to investigate. Those sizes cannot be subtracted directly from the compressed total.

| Candidate | Installed size | Evidence |
|---|---:|---|
| Production `node_modules` | 1.2 GB | Even after pruning development dependencies, PDFs and email still needed packages at runtime. |
| `wkhtmltopdf-binary` | 436 MB | No application calls found. The exercised PDF path launched Chromium. |
| Global MJML 4.18.0 | 27 MB | The Rails integration required version 5 and selected the project-local 5.2.2 binary. |
| Specs and tests | 44 MB | The image included test sources because the ignore rule covered only a temporary directory. |

For a similar audit, start inside the final image in the application working directory.

```bash
du -sh node_modules /usr/local/bundle spec test
command -v node
command -v mjml
node -p 'require.resolve("puppeteer")'
node -p 'require.resolve("mjml")'
```

Shell lookup and module resolution answer different questions. Trace the actual Ruby wrapper too. I would remove one candidate per change and render a representative PDF and email from the resulting image.

## Rebuild the unchanged image first

The local control build already failed. An unpinned Chromium install picked up version 148 while Puppeteer stayed at 15.3.0. The browser connected, then `Target.createTarget` failed with a closed target. That confirmed the active PDF path and exposed a version mismatch to investigate before attributing failures to a smaller image. I did not verify a working replacement pair.

## Would skipping the image make tests faster?

A separate proposal was to run RSpec directly on runners with cached dependencies. In one baseline run the image build took 3.93 minutes. The five parallel shards took 4.68, 4.58, 4.26, 4.73 and 4.20 minutes. The critical path was about **8.66 minutes** before scheduling overhead.

If each shard installs dependencies itself, time the slowest complete shard including setup. Compare warm and cold caches, and verify native gems load against the runner’s system libraries. A faster warm run can hide an expensive cache miss on every shard. The archive contains the proposal and baseline only. It establishes neither a speedup nor a final image size.
