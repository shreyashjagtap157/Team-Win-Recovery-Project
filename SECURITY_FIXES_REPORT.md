Security & Safety Scan Report

Scope: Repo-wide grep for common unsafe C functions and patterns: `sprintf`, `strcpy`, `strcat`, `gets`, `strncpy`, `memcpy`.

Summary:
- Matches found: many occurrences across the codebase (200+ matched entries in initial scan).
- Files with notable unsafe patterns:
  - adbbu/libtwadbbu.cpp — fixed: validated read size before memcpy, added open() checks.
  - orscmd/orscmd.cpp — fixed: replaced repeated sprintf command-builder with snprintf-based builder.
  - fb2png/main.c and fb2png/adb_screenshoot.c — fixed: replaced trivial sprintf("%s") with snprintf.
  - Multiple files with `sprintf` formatting (time/date, tmp buffers) — review needed for buffer size correctness.
  - Many `strcpy`/`strcat` usages where bounds are not checked; some are benign (copying literals), others are high-risk.
  - Numerous `memcpy` uses that assume source lengths — many appear safe (copying known struct sizes), but several require review when reading from external data (adb, archives, network).

Prioritized recommendations:
1. Run a static-analysis pass (clang-tidy/scan-build) to produce precise diagnostics and suggested fixes. This will catch format-string vs. buffer-size mismatches and flagged unsafe calls.
2. Add CI job that runs `clang-tidy` and `cppcheck` for C/C++ files; fail the build on critical issues.
3. For immediate, low-risk fixes (already applied):
   - Replace `sprintf(dst, "%s", src)` with `snprintf(dst, sizeof(dst), "%s", src)` where `dst` is a local array.
   - Replace repeated `sprintf`-based builders with `snprintf` and length checks.
   - Add explicit read-length checks before `memcpy` when data comes from IO.
4. For `strcpy`/`strcat` occurrences: prefer `strlcpy`/`strlcat` where available, or `snprintf`/`strncpy`+manual null termination with clear buffer size variables.
5. Audit `strncpy` uses for missing null termination; add `buf[sizeof(buf)-1]=0` when the length may equal the buffer size.
6. For `memcpy` copying from external sources, ensure the read bytes >= copied size and check return values.

Concrete next steps I can perform (choose one or multiple):
- A: Run `clang-tidy`/`scan-build` across the repo and create a prioritized fix list (recommended).
- B: Automatically convert remaining trivial `sprintf("%s")` patterns (done for a few files) across the repo.
- C: Attempt automated replacements of `strcpy`/`strcat` to safer forms (risky; requires manual review).

I added a GitHub Actions workflow and a local helper script to run the static analysis:

- `.github/workflows/static-analysis.yml` — runs `clang-tidy` and `cppcheck` in CI (Ubuntu).
- `tools/run_static_analysis.sh` — helper script to generate a compilation database and run `clang-tidy`/`cppcheck` locally.

Run the helper script or enable the workflow in your fork to perform a full scan (CI will provide actionable diagnostics).

Commands to run locally to reproduce my analysis and continue (Windows PowerShell):

```powershell
# Install clang tools (if not installed) and run scan-build
# Example on systems with clang: adjust for Windows/WSL accordingly
scan-build --use-cc=clang --status-bugs make -j8
# Or run clang-tidy via a compilation database (generate with bear):
bear -- make -j8
clang-tidy -p=./compile_commands.json $(git ls-files '*.c' '*.cpp') -- -Iinclude
```

Files changed in this pass:
- adbbu/libtwadbbu.cpp
- orscmd/orscmd.cpp
- fb2png/main.c
- fb2png/adb_screenshoot.c

If you want me to proceed, pick one: (A) run clang-tidy/scan-build and produce fixes, (B) auto-convert trivial remaining sprintf patterns, or (C) auto-convert strcpy/strcat (I will request manual review for high-risk changes). 

End of report.
