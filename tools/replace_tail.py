"""replace_tail.py FILE MARKER NEWFILE : replaces everything from the first line starting with MARKER to EOF."""
import sys
f, marker, new = sys.argv[1], sys.argv[2], sys.argv[3]
s = open(f, encoding="utf-8").read()
i = s.index("\n" + marker) + 1
s = s[:i] + open(new, encoding="utf-8").read()
open(f, "w", encoding="utf-8").write(s)
print("replaced tail of", f)
