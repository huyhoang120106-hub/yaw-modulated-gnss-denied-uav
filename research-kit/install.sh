#!/bin/bash
# Install the research kit into a project:  bash install.sh /path/to/project [research_dir]
# Copies the rk-* skills into <project>/.claude/skills/ (skips any that exist) and the templates into
# <project>/<research_dir>/ (default: research), creating PROJECT_MAP.md and an empty LESSONS.jsonl if absent.
set -e
KIT="$(cd "$(dirname "$0")" && pwd)"
P="${1:?usage: install.sh /path/to/project [research_dir]}"
R="${2:-research}"
mkdir -p "$P/.claude/skills" "$P/$R/templates"
for s in "$KIT"/skills/*; do
  n=$(basename "$s")
  if [ -e "$P/.claude/skills/$n" ]; then echo "skip existing skill $n"; else cp -r "$s" "$P/.claude/skills/$n"; echo "skill $n"; fi
done
cp -n "$KIT"/templates/STAGE_criteria.md "$KIT"/templates/STAGE_report.md "$KIT"/templates/CLAUDE_snippet.md "$P/$R/templates/" 2>/dev/null || true
[ -e "$P/$R/PROJECT_MAP.md" ] || cp "$KIT/templates/PROJECT_MAP.md" "$P/$R/PROJECT_MAP.md"
[ -e "$P/$R/LESSONS.jsonl" ] || : > "$P/$R/LESSONS.jsonl"
cp -n "$KIT/LICENSE-NOTE.md" "$P/.claude/skills/RESEARCH-KIT-NOTE.md" 2>/dev/null || true
echo "done. Next: paste $R/templates/CLAUDE_snippet.md into the project's CLAUDE.md and fill $R/PROJECT_MAP.md."
