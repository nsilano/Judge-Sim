#!/usr/bin/env python3
"""Testimony audit: (1) 'jury' in any testimony line, since trials here are bench trials; (2) answers within one witness's
examination that repeat each other (shared content words / shared phrases); (3) a question already answered by an earlier answer.
Usage: testimony_audit.py [files...]  -> report on stdout."""
import re, sys, glob, os
GAME = os.path.join(os.path.dirname(__file__), '..', '..', 'JudgeSim', 'Game')
def balanced(s, i, open_c, close_c):
    depth = 0; j = i; instr = False
    while j < len(s):
        c = s[j]
        if instr:
            if c == '\\': j += 2; continue
            if c == '"': instr = False
        else:
            if c == '"': instr = True
            elif c == open_c: depth += 1
            elif c == close_c:
                depth -= 1
                if depth == 0: return j
        j += 1
    return -1

def arg(block, name, open_c='[', close_c=']'):
    m = re.search(r'\b' + name + r':\s*' + re.escape(open_c), block)
    if not m: return None
    i = m.end() - 1
    j = balanced(block, i, open_c, close_c)
    return block[i:j + 1] if j > 0 else None

def strings(s):
    return [x for x in re.findall(r'"((?:[^"\\]|\\.)*)"', s)]

def wc(t): return len(re.sub(r'\\"', '', t).split())

def lines_of(exam_src):
    # each .direct("q", "a") / .cross("q", "a") -> (kind, q, a)
    out = []
    for m in re.finditer(r'\.(direct|cross)\(\s*"((?:[^"\\]|\\.)*)"\s*,\s*"((?:[^"\\]|\\.)*)"\s*\)', exam_src or ''):
        out.append((m.group(1), m.group(2), m.group(3)))
    return out
STOP = set("the a an and or but of to in on at for with was were is are it its i my me he she they them his her their this that there then than so as by from had has have not no did do does you your we our us be been being said saying about into out up over after before one two three just very some any also would could should".split())
def words(t):
    t = re.sub(r'\{[^}]*\}', ' ', t.lower())
    return [w for w in re.findall(r"[a-z0-9']+", t) if w not in STOP and len(w) > 2]
def grams(ws, n=4): return {tuple(ws[i:i+n]) for i in range(len(ws)-n+1)}
def groups(block):
    # each witness block: exam:, defendant:, and any other [ .direct... ] arrays
    out = []
    for name in ('exam', 'defendant'):
        a = arg(block, name)
        if a: out.append((name, lines_of(a)))
    for m in re.finditer(r'\bexam\w*:\s*\[', block):
        pass
    return out
files = [a for a in sys.argv[1:] if not a.startswith('--')] or sorted(glob.glob(os.path.join(GAME, 'Story*.swift')) + glob.glob(os.path.join(GAME, 'FollowUpCases*.swift')))
jury, dup, total = [], [], 0
for f in files:
    src = open(f).read()
    for m in re.finditer(r'key:\s*"([^"]+)"', src):
        key = m.group(1)
        start = m.start(); nxt = src.find('key: "', m.end())
        block = src[start: nxt if nxt > 0 else len(src)]
        for name, lines in groups(block):
            total += 1
            for kind, q, a in lines:
                if re.search(r'\bjur(y|ors)\b', q + ' ' + a, re.I): jury.append((key, name, q))
            for kind in ('direct', 'cross'):
                ls = [(q, a) for k, q, a in lines if k == kind]
                for i in range(len(ls)):
                    wi = words(ls[i][1]); gi = grams(wi)
                    for j in range(i+1, len(ls)):
                        wj = words(ls[j][1]); gj = grams(wj)
                        si, sj = set(wi), set(wj)
                        if not si or not sj: continue
                        ov = len(si & sj) / min(len(si), len(sj))
                        shared = len(gi & gj)
                        if shared >= 1 or (ov >= 0.6 and len(si & sj) >= 5):
                            dup.append((key, name, kind, ls[i][0], ls[j][0], round(ov, 2), shared, ls[i][1], ls[j][1]))
print(f"{total} examinations; {len(jury)} lines mention a jury; {len(dup)} repeated-answer pairs in {len({d[0] for d in dup})} stories")
for k, n, q in jury[:3000]: print("JURY", k, n, "|", q)
for d in dup:
    if d[5] >= 0.7 or d[6] >= 2 or '--all' in sys.argv:
        print("DUP", d[0], d[1], d[2], "ov", d[5], "g", d[6]); print("  Q1:", d[3]); print("  A1:", d[7]); print("  Q2:", d[4]); print("  A2:", d[8])
