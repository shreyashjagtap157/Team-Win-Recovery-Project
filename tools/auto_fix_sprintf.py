#!/usr/bin/env python3
import os, re, subprocess, sys, time

root = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
os.chdir(root)

timestamp = int(time.time())
branch = f"wip/autofix-sprintf-{timestamp}"
print(f"Creating branch {branch}")
subprocess.run(["git", "fetch", "origin"])
res = subprocess.run(["git", "checkout", "-b", branch], capture_output=True, text=True)
print(res.stdout, res.stderr)

changed_any = False

# collect files
proc = subprocess.run(["git", "ls-files", "*.c", "*.cpp", "*.h", "*.hpp"], capture_output=True, text=True)
files = [p for p in proc.stdout.splitlines() if p]

for f in files:
    try:
        with open(f, 'r', encoding='utf-8', errors='ignore') as fh:
            s = fh.read()
    except Exception as e:
        print(f"skip {f}: {e}")
        continue
    if 'sprintf(' not in s:
        continue
    original = s
    # find occurrences and replace only when a local fixed-size char[] exists
    for m in re.finditer(r"sprintf\s*\(\s*([&*\w]+)\s*,", s):
        buf = m.group(1)
        buf_name = re.sub(r'[&*]', '', buf)
        if re.search(rf"char\s+{re.escape(buf_name)}\s*\[[^\]]+\]", s):
            # perform a single replacement for this occurrence
            s = s[:m.start()] + re.sub(rf"sprintf\s*\(\s*{re.escape(buf)}\s*,", f"snprintf({buf_name}, sizeof({buf_name}),", s[m.start():], count=1)
            changed_any = True
    if s != original:
        with open(f, 'w', encoding='utf-8') as fh:
            fh.write(s)
        print(f"Patched {f}")

if changed_any:
    subprocess.run(["git", "add", "-A"])
    subprocess.run(["git", "commit", "-m", "autofix: convert local sprintf to snprintf (conservative auto-fix)"])
    subprocess.run(["git", "push", "-u", "origin", branch])
    print(f"Pushed branch {branch} with auto-fixes")
else:
    print("No safe auto-fixes found")
    subprocess.run(["git", "checkout", "-"], check=False)
    subprocess.run(["git", "branch", "-D", branch], check=False)
