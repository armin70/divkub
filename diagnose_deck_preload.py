#!/usr/bin/env python3
"""Read-only project audit for Godot deck resource failures.
Place this file beside project.godot and run: py diagnose_deck_preload.py
No project files are changed. Generates deck_preload_report.txt.
"""
from pathlib import Path
from collections import defaultdict, deque
import re
import sys

ROOT = Path(sys.argv[1]).resolve() if len(sys.argv)>1 else Path(__file__).resolve().parent
ENTRY = 'data/deck_builder/default_deck_builder_settings.tres'
REPORT = ROOT / 'deck_preload_report.txt'
EXT_PATH = re.compile(r'\bpath\s*=\s*["\']res://([^"\']+)["\']')
SCRIPT_PATH = re.compile(r'\b(?:preload|load)\s*\(\s*["\']res://([^"\']+)["\']')
EXTENDS_PATH = re.compile(r'^\s*extends\s+["\']res://([^"\']+)["\']')
SHADER_PATH = re.compile(r'^\s*#include\s+["\']res://([^"\']+)["\']')
CLASS_NAME = re.compile(r'^\s*class_name\s+([A-Za-z_]\w*)\b')
SCAN_EXT = {'.tres', '.tscn', '.gd', '.gdshader', '.gdshaderinc'}
EXCLUDED_DIRS = {'.godot', '.git', '.idea', '.vs', '__pycache__', 'node_modules'}
KNOWN_PROBLEM_PARTS = ['OldVfx/', 'BinbunVFX_Vol2/', 'VFXElectricBallBB.gd', 'ground_streaks.gdshader']

def read_lines(path):
    try:
        with path.open('r', encoding='utf-8-sig', errors='replace') as f:
            for i, line in enumerate(f, 1):
                yield i, line
    except OSError:
        return

def dependencies(path):
    if path.suffix not in SCAN_EXT:
        return []
    found = []
    for i, line in read_lines(path):
        pats = (EXT_PATH,) if path.suffix in ('.tres', '.tscn') else ((SCRIPT_PATH, EXTENDS_PATH) if path.suffix == '.gd' else (SHADER_PATH,))
        for p in pats:
            for m in p.finditer(line):
                found.append((m.group(1).replace('\\', '/'), i))
    return found

def allowed(path):
    return not any(x in EXCLUDED_DIRS for x in path.parts)

def main():
    out = []
    def say(*vals):
        out.append(' '.join(map(str, vals)))
    say('Godot Deck Builder preload diagnostic (read-only)')
    say('Project:', ROOT)
    if not (ROOT / 'project.godot').is_file():
        say('ERROR: project.godot not found. Put this script next to project.godot.')
    if not (ROOT / ENTRY).is_file():
        say('ERROR: entry resource missing:', ENTRY)
    else:
        q = deque([(ENTRY, [ENTRY])]); seen = set(); missing = {}
        while q:
            rel, chain = q.popleft()
            if rel in seen: continue
            seen.add(rel)
            path = ROOT / rel
            if not path.is_file():
                missing.setdefault(rel, chain)
                continue
            for child, lineno in dependencies(path):
                if child.startswith('uid://'): continue
                if child in seen:continue
                q.append((child, chain + [f'{rel}:{lineno}', child]))
        say('\n--- Resource dependency graph ---')
        say('Resources examined:',len(seen),'Missing referenced files:',len(missing))
        for path, chain in sorted(missing.items(), key=lambda item: (0 if Path(item[0]).suffix in {'.gd', '.tscn', '.tres', '.gdshader', '.gdshaderinc'} else 1, item[0])):
            say('MISSING:',path)
            say('   VIA:', ' -> '.join(chain[:-1]))
    say('\n--- Previously reported VFX paths (reference locations) ---')
    ref_hits = []
    class_defs = defaultdict(list)
    try:
        all_files = (f for f in ROOT.rglob('*') if f.is_file() and f.suffix in SCAN_EXT and allowed(f.relative_to(ROOT)))
        for file in all_files:
            rel = file.relative_to(ROOT).as_posix()
            for ln, line in read_lines(file):
                if file.suffix == '.gd':
                    mt = CLASS_NAME.match(line)
                    if mt: class_defs[mt.group(1)].append(f'{rel}:{ln}')
                if 'res://' in line and any(part in line for part in KNOWN_PROBLEM_PARTS):
                    # Textual references only; lines may contain paths already fixed.
                    ref_hits.append((rel,ln,line.strip()[:320]))
    except OSError as e:
        say('WARNING: all-files scan incomplete:',e)
    for rel,ln,line in ref_hits[:120]:
        say(f'{rel}:{ln}: {line}')
    if not ref_hits:say('(No matching VFX references found)')
    if len(ref_hits)>120:say(f'... and {len(ref_hits)-120} additional matching lines')
    say('\n--- Duplicate GDScript global class names ---')
    duplicates={k:v for k,v in class_defs.items() if len(v)>1}
    for key,vals in sorted(duplicates.items()):
        say(key,':',', '.join(vals))
    if not duplicates:say('(None found)')
    say('\nNOTE: This checks files and duplicate class names only. A shader/script can exist but fail to compile. Godot Output/Debugger still needed for those errors.')
    result='\n'.join(out)+'\n'
    print('\n'.join(out[:55]))
    if len(out) > 55:
        print(f'... {len(out)-55} additional report lines saved in the text file.')
    try:
        REPORT.write_text(result, encoding='utf-8')
        print('Saved report:',REPORT)
    except OSError as e:
        print('Could not write report:',e)

if __name__ == '__main__':
    main()
