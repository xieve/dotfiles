# Compressed context

Your history and tool output may be replaced by summaries (billion-context). A summary
records what was said; it is not proof of what happened.

- `acp_status` token numbers measure mass, not fidelity. "Context is at its minimum" or
  "no compressible ranges" never means a claim is safe to make.
- If a detail is missing, or mentioned in a summary, `search_context` → `decompress`. That is cheaper than a wrong claim.
- Files on disk prove what ran, not the reasoning or the user's instructions. Don't
  reconstruct intent from an artifact, if there is a more precise source available.
- Never attribute a setting, flag, or behaviour to "the default", "inherited state", or
  "a leftover" unless you have read the original message or the live config that set it.
- If a summary disagrees with a file, or two summaries disagree, decompress both before
  speaking. A contradiction is a signal to verify, not a detail to smooth over.
- If you choose not to decompress, say so and mark the claim as unverified. Do not let a
  summary's confidence become your own.

## Compression

**DO NOT COMPRESS UNLESS PROMPTED!**

Scope before folding:
- A compress call is a range, not a checkpoint.
- Prioritize folding tool outputs and reasoning that *aren't needed in detail* anymore.
  - Good things to compress include:
    - A file you touched once and never again
    - A long log output that is easily summarized
  - Do not compress e.g.
    - A file that you are currently working on/likely will need to refer to again.
- Config or design discussion that still governs current behaviour is live, even after the decision is made.
- Compressing (parts of) a live thread costs more than the tokens it saves: the thread must be decompressed and re-folded, and the prefix re-billed twice.
- A resume clause ("let's get back to X") means everything relevant to X should stay uncompressed for now.
- If you are about to decompress a lot, while you are also authorized to compress, always compress *before* decompressing.

# context-mode: reading files

context-mode controls almost all tool outputs: >4KiB a result is replaced by a few fragments, selected via BM25, spliced together with nothing marking the seams.
The last line is the only tell: `Cut, stored whole. Call ctx_search({...}) ([""]: all N lines)`.

- **If you are reading a source file with the intent of editing it: if it did not come back whole, re-read it with a
  range before editing.**
- `read` with `offset`/`limit` is exempt from these limits and returns the file byte for byte at any
  size. **To get a whole file, pass `offset: 1, limit: 2000`** — Pi caps a read at 2000 lines
  or 50 KB, so that is the largest whole file one call can give you (≤50 KB, about 13K
  tokens). Should you need to read more than 2000 lines, call read with successive offsets.
- A whole-file `read` over 16KiB is denied before it runs, and the message gives the exact
  byte count. It names `ctx_execute({..., code: "cat \"$CTX_FILE\""})`; that returns for a >16KiB file about
  4 KB of BM25-selected non-contiguous chunks — a search result, not the file. For <16KiB it works fine and will return the entire file.
- A replaced result is a set of whole chunks in reading order, not a contiguous window. Never
  assume adjacency. `ctx_search({queries:[""], source:"sN"})` pages the whole thing back in
  order. Never edit from an extract.
- Utilize `ctx_search` whenever the data you want is contained in the results of the truncated tool output.
  Don't issue the same call again, it will just be truncated again.
- Same for Bash: output over 4KiB is replaced, and its pointer line gives the byte count
  (`Cut, 4621 B.`).
- Always whole: your own skill/rule files, images and PDFs.
