"""World 2 - Altın Çöl: crumbling blocks, saws on rails, springs."""
from lvl import Level, boss_arena


def levels():
    out = []

    # 2-1: crumbling bridges and steps
    L = Level("Çöken Köprü", 40, 12, 7.5)
    L.ground(0, 6, 10).put(2, 9, "P")
    L.row(7, 12, 10, "x")
    L.ground(13, 16, 10)
    L.put(18, 9, "x").put(20, 8, "x").put(22, 7, "x")
    L.ground(24, 27, 8)
    L.row(28, 33, 8, "x").put(30, 6, "s")
    L.ground(34, 39, 8).put(37, 7, "G")
    out.append(L)

    # 2-2: springs up, then a drop onto a spring in a spike bed
    L = Level("Yaylar", 30, 16, 7.0)
    L.ground(0, 29, 14).put(2, 13, "P")
    L.put(6, 13, "o")
    L.row(8, 13, 9, "#").put(12, 8, "o")
    L.row(15, 20, 4, "#").put(17, 2, "s")
    L.row(15, 25, 13, "^").put(22, 13, "o")
    L.row(24, 29, 9, "#").put(27, 8, "G")
    out.append(L)

    # 2-3: saws on rails
    L = Level("Raylı Testere", 44, 12, 9.0)
    L.ground(0, 43, 10).put(1, 9, "P")
    L.saw([(6, 9), (12, 9)], 3.0)
    L.fill(15, 10, 17, 11, ".").saw([(16, 4), (16, 9)], 3.5)
    L.fill(21, 8, 23, 9).saw([(20, 7), (24, 7), (24, 9), (20, 9)], 3.0, loop=True)
    L.fill(27, 10, 30, 11, ".").saw([(26, 6), (31, 6)], 3.0).saw([(26, 6), (31, 6)], 3.0, phase=0.5)
    L.put(28, 7, "s")
    L.fill(36, 8, 43, 9).saw([(35, 5), (35, 9)], 4.0).put(40, 7, "G")
    out.append(L)

    # 2-4: crumbling tower climb
    L = Level("Çöken Kule", 20, 22, 7.5)
    L.ground(0, 19, 20).row(5, 19, 19, "^").put(2, 19, "P")
    for (x0, y) in [(1, 17), (6, 15), (11, 13), (6, 11), (1, 9), (6, 7), (11, 5)]:
        L.row(x0, x0 + 2, y, "x")
    L.row(1, 3, 9, "#")  # one solid ledge halfway up: the checkpoint
    L.saw([(4, 12), (14, 12)], 2.5)
    L.fill(14, 3, 19, 3).put(17, 2, "G")
    L.put(2, 4, "s")
    out.append(L)

    # 2-5: springs between saws
    L = Level("Yay ve Testere", 40, 16, 8.0)
    L.ground(0, 5, 14).put(2, 13, "P")
    L.row(6, 39, 15, "^")
    L.fill(8, 14, 9, 15).put(9, 13, "o")
    L.row(12, 15, 9, "#")
    L.fill(18, 14, 19, 15).put(18, 13, "o").saw([(17, 10), (21, 10)], 3.0)
    L.row(22, 26, 9, "#").row(22, 26, 5, "#").row(22, 26, 6, "v").put(24, 7, "s")
    L.fill(28, 14, 29, 15).put(29, 13, "o")
    L.row(32, 39, 9, "#").put(37, 8, "G")
    out.append(L)

    # 2-6: keep running - the floor crumbles behind you
    L = Level("Kum Saati", 42, 12, 8.5)
    L.ground(0, 3, 10).put(1, 9, "P")
    L.row(4, 35, 10, "x").row(4, 35, 11, "^")
    L.put(10, 9, "X").fill(18, 8, 18, 9, "X").put(26, 9, "X")
    L.saw([(12, 6), (22, 6)], 4.0).saw([(24, 6), (33, 6)], 4.0, phase=0.5)
    L.put(18, 5, "s")
    L.ground(36, 41, 10).put(39, 9, "G")
    out.append(L)

    # 2-7: saw storm
    L = Level("Testere Fırtınası", 46, 14, 11.5)
    L.ground(0, 45, 12).put(1, 11, "P")
    L.fill(8, 10, 9, 11).saw([(7, 9), (10, 9), (10, 11), (7, 11)], 3.5, loop=True)
    L.fill(17, 8, 19, 11).saw([(16, 7), (20, 7), (20, 11), (16, 11)], 4.0, loop=True)
    L.put(18, 5, "s")
    L.fill(24, 12, 27, 13, ".").saw([(25, 6), (25, 11)], 4.0).saw([(26, 6), (26, 11)], 4.0, phase=0.5)
    L.fill(32, 9, 34, 11)
    L.saw([(31, 8), (35, 8), (35, 11), (31, 11)], 4.5, loop=True)
    L.saw([(31, 8), (35, 8), (35, 11), (31, 11)], 4.5, loop=True, phase=0.5)
    L.fill(40, 9, 45, 11).put(43, 8, "G")
    out.append(L)

    # 2-8: desert finale
    L = Level("Çöl Finali", 54, 16, 10.5)
    L.ground(0, 5, 14).put(2, 13, "P")
    L.row(6, 11, 14, "x").saw([(7, 13), (11, 13)], 2.5)
    L.ground(12, 15, 14).put(15, 13, "o")
    L.row(17, 22, 9, "#").saw([(20, 4), (20, 8)], 3.5).put(19, 6, "s")
    L.row(23, 40, 15, "^")
    L.put(25, 9, "x").put(28, 8, "x").put(31, 9, "x").put(34, 8, "x")
    L.saw([(24, 6), (35, 6)], 3.0)
    L.fill(37, 13, 38, 15).put(38, 12, "o")
    L.fill(41, 8, 53, 15).saw([(45, 5), (45, 7)], 3.0).put(51, 7, "G")
    out.append(L)
    # boss
    out.append(boss_arena("Kum Kurdu", "worm"))
    return out
