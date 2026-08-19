---
name: code-verification
description: Run real static-analysis tools (pyright, ruff, shellcheck, clang analyzer, cppcheck) on code instead of reasoning about what they would report. Use whenever writing, editing, or reviewing Python, shell, or C++ code — before claiming code is correct, when a type/lint warning needs explaining, when fixing a reported diagnostic, or when asked whether code has problems.
---

# Code verification

Run the tool. Do not predict its output.

Every time a claim about code is checked rather than asserted, the answer can
differ from expectation. Reasoning produces a plausible answer; the tool
produces the actual one.

## The workflow

1. **Baseline first.** Run the checker before changing anything. If it is
   already noisy, you need to know that to tell your errors from existing ones.
2. **Reproduce the reported problem.** If the user cites a warning, get the tool
   to emit that exact warning before fixing it. A fix for a misdiagnosed problem
   is worse than no fix.
3. **Change, then re-run.** Confirm the specific diagnostic is gone and no new
   ones appeared.
4. **Confirm the signal still fires.** Break the fix deliberately in a scratch
   copy and check the warning returns. A warning that never appears is
   indistinguishable from one that was correctly silenced — this step is what
   separates a real fix from a suppression.

Step 4 is the one most often skipped and the one that catches false confidence.

## Tools

Everything below runs with **no local install**. Only `npx` and `cmake` are
present on this machine by default; prefer these invocations over asking the
user to install anything.

### Python

```bash
npx --yes pyright <file>          # types, unbound vars, unreachable code
uvx ruff check <file>             # lint; needs uv, falls back to pip install ruff
python3 -m py_compile <file>      # syntax only, always available
```

`pyright` is what VS Code runs, so its output matches what the user sees in the
editor. Expected clean output: `0 errors, 0 warnings, 0 informations`.

Verify the interpreter version matters: code may run under a different Python
than your shell's (`/usr/bin/python3` is 3.9.6 here, the shell's may be newer).

### Shell

```bash
npx --yes shellcheck <file>       # first run downloads the binary, then caches
bash -n <file>                    # syntax only, instant
```

`shellcheck` catches unquoted expansions, `[` vs `[[` issues, and word-splitting
bugs — the failure modes that only show up on paths with spaces.

### C++

```bash
clang --analyze -x c++ <file> -o /dev/null    # static analyzer, no install
clang -fsyntax-only -Wall -Wextra <file>      # fast syntax + warnings
npx --yes cppcheck <file>                     # second opinion, different checks
```

`clang` ships with the Xcode command line tools and is already present.
`clang-tidy` is **not** installed and is not available via `xcrun`.

For a real project, generate a compile database first so the analyzer sees the
right includes and flags:

```bash
cmake -S . -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
```

Without `compile_commands.json`, single-file analysis will report spurious
missing-header errors on anything non-trivial. Say so rather than reporting
those as real findings.

### JSON / config

```bash
python3 -m json.tool <file> > /dev/null       # validates, exits nonzero on error
```

## The bundled script

`check.sh` detects file type by extension and runs the right checker:

```bash
~/.claude/skills/code-verification/check.sh path/to/file [more files...]
```

It is the preferred entry point — it avoids misremembered flags, and the user
can run it themselves outside Claude. Read it before extending it.

## Reporting results

- Quote the tool's actual output. Do not paraphrase a diagnostic.
- If a tool is unavailable and cannot be run, say that plainly instead of
  substituting your own analysis for it.
- Distinguish "the tool reports nothing" from "I believe this is correct."
  Only the first is a verified claim.
- A false positive is still worth fixing when the correct annotation exists —
  noise trains people to ignore the channel that carries real signal.
