# code-verification

A [Claude Code skill](https://code.claude.com/docs/en/skills) that makes the agent
**run static-analysis tools instead of reasoning about what they would report**.

Also usable as a standalone script — `check.sh` works with no agent involved.

---

## Why

Ask a language model whether code has a type error and it will give you a
plausible answer. Ask a type checker and you get the actual one. These diverge
more often than the confident tone of the first answer suggests.

This skill makes "run the tool" the default: it loads when code is being written
or reviewed and supplies the per-language invocations, so the agent has no reason
to substitute its own analysis for a checker's.

Every command works **without a local install** — `npx` fetches and caches on
first use. That matters: guidance that begins "first, install pyright" gets
skipped.

## Install

```bash
git clone https://github.com/RF1928/code-verification ~/.claude/skills/code-verification
```

Claude Code discovers skills in `~/.claude/skills/`. It loads on demand, when the
task matches the description — no always-on context cost.

## Standalone use

```bash
./check.sh src/main.py scripts/deploy.sh src/engine.cpp
```

Exit codes: `0` clean · `1` findings · `2` usage error. Usable in a pre-commit
hook or CI step.

## Coverage

| Language | Tools | Install needed |
|---|---|---|
| Python | `pyright`, `ruff` | none (`npx` / `uvx`) |
| Shell | `shellcheck`, `bash -n` | none (`npx`) |
| C / C++ | `clang --analyze`, `clang -fsyntax-only`, `cppcheck` | none (clang ships with Xcode CLT) |
| JSON | `python3 -m json.tool` | none |

`clang-tidy` is deliberately not used — it isn't in the Xcode command line tools
and isn't available via `xcrun`. `clang --analyze` is, and catches the same class
of defect on single files.

For real C++ projects, generate a compile database first:

```bash
cmake -S . -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
```

Without it, single-file analysis reports spurious missing-header errors. The skill
instructs the agent to say so rather than report them as findings.

## The workflow it enforces

1. **Baseline first** — run the checker before changing anything. Pre-existing
   noise has to be distinguishable from what you introduce.
2. **Reproduce the reported problem** — get the tool to emit the exact diagnostic
   before fixing it. A fix for a misdiagnosed problem is worse than no fix.
3. **Change, then re-run** — confirm the diagnostic is gone and nothing new
   appeared.
4. **Confirm the signal still fires** — break the fix deliberately in a scratch
   copy and check the warning returns.

Step 4 is the one that gets skipped, and it's the one that distinguishes a fix
from a suppression.

### Worked example

A guard script produced three "possibly unbound" errors. The variable was in fact
always bound: the function above it always called `sys.exit()`. Annotated `-> None`,
a checker assumes it returns.

The fix was `-> NoReturn`. Verification:

| State | pyright |
|---|---|
| Before | 3 errors |
| After annotation | **0 errors** |
| Annotation reverted in a scratch copy | 3 errors return |

The third row is step 4, and it's what proved the annotation was doing the work.
Without it, "0 errors" is equally consistent with having accidentally silenced a
real check.

The bug that annotation guards against is worth stating: if that function were
ever edited so it *could* return, control would fall through to an `allow()` —
silently, failing open. That regression would produce warnings identical to the
original false positive. Keeping the baseline clean is what keeps the signal
meaningful.

## Reporting rules the skill sets

- Quote the tool's actual output; don't paraphrase a diagnostic.
- If a tool can't be run, say so — don't substitute your own analysis for it.
- Distinguish "the tool reports nothing" from "I believe this is correct." Only
  the first is verified.

## Licence

MIT
