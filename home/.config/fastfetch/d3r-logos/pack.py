# ASCII-лого из «+» → четвертные блоки: каждые 2×2 знака → один символ; скобки и «3» — $2, «d», «r» — $5
import sys
src = open(sys.argv[1]).read().rstrip("\n").split("\n")
off = int(sys.argv[2]) if len(sys.argv) > 2 else 0       # сдвиг сетки по горизонтали (0/1) — что ровнее ляжет
W = max(map(len, src)) + 2; rows = [(" " * off + l).ljust(W) for l in src]
if len(rows) % 2: rows.append(" " * W)
reg = [(0, 2), (10, 5), (27, 2), (42, 5), (57, 2)]           # колонки исходника, как в d3r.txt
col = lambda x: [c for s, c in reg if s <= x - off][-1] if x - off >= 0 else 2
Q = " ▘▝▀▖▌▞▛▗▚▐▜▄▙▟█"
out = []
for y in range(0, len(rows), 2):
    line, cur = "", None
    for x in range(0, W, 2):
        p = [rows[y][x], rows[y][x + 1], rows[y + 1][x], rows[y + 1][x + 1]]
        m = sum(1 << i for i, ch in enumerate(p) if ch != " ")
        if m:
            c = col(x if p[0] != " " or p[2] != " " else x + 1)
            if c != cur: line += f"${c}"; cur = c
        line += Q[m]
    out.append(line.rstrip())
print("\n".join(out))
