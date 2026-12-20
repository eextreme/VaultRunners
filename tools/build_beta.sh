#!/bin/bash
# Export a Windows build for beta testers. The work is done by build_beta.py (see there).
#   GODOT=/path/to/Godot4.7.exe bash tools/build_beta.sh
exec python "$(dirname "${BASH_SOURCE[0]}")/build_beta.py" "$@"
