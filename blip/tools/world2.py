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
    # 2-9: springs up a tower, crumbling steps at the top
    L = Level("Yay Kulesi", 22, 24, 9.0)
    L.ground(0, 21, 22).put(2, 21, "P")
    L.row(6, 21, 21, "^").put(4, 21, "o")
    L.row(6, 9, 17, "-").put(9, 16, "o")
    L.row(12, 15, 12, "-").put(15, 11, "o")
    L.saw([(16, 9), (20, 9)], 2.0)
    L.row(17, 21, 7, "-").put(19, 4, "s")
    L.put(14, 5, "x").put(11, 4, "x")
    L.row(2, 8, 3, "#").put(4, 2, "G")
    L.wp((7, 16), (13, 11), (19, 6), (11, 3))
    out.append(L)

    # 2-10: crumbling steps over a spike pit
    L = Level("Kum Basamakları", 46, 14, 9.5)
    L.ground(0, 5, 12).put(2, 11, "P")
    L.row(6, 36, 13, "^")
    L.row(8, 9, 11, "x")
    L.row(12, 14, 10, "x")
    L.row(17, 19, 11, "#").saw([(16, 8), (20, 8)], 2.5)
    L.row(23, 25, 9, "x").put(24, 6, "s")
    L.row(28, 30, 10, "x")
    L.fill(33, 12, 34, 13).put(34, 11, "o")
    L.fill(37, 8, 45, 13).put(43, 7, "G")
    out.append(L)

    # 2-11: saws on rails along a long run
    L = Level("Testere Treni", 48, 12, 9.5)
    L.ground(0, 47, 10).put(1, 9, "P")
    L.saw([(5, 9), (10, 9)], 2.5)
    L.fill(13, 8, 14, 9)
    L.fill(18, 10, 21, 11, ".").row(18, 21, 10, "x")
    L.saw([(25, 5), (25, 9)], 3.0)
    L.fill(29, 9, 31, 9).put(30, 6, "s")
    L.saw([(34, 9), (40, 9)], 3.0, phase=0.5)
    L.fill(43, 9, 47, 9).put(45, 8, "G")
    out.append(L)

    # 2-12: sand castle - springs, a guarded walkway, falling bridges
    L = Level("Kum Kalesi", 50, 16, 10.5)
    L.ground(0, 6, 14).put(2, 13, "P")
    L.row(7, 49, 15, "^")
    L.fill(9, 13, 10, 15).put(10, 12, "o")
    L.row(13, 18, 8, "-").saw([(13, 4), (18, 4)], 2.5)
    L.row(21, 26, 9, "x")
    L.fill(29, 11, 31, 15)
    L.row(33, 38, 10, "-").put(36, 7, "s")
    L.row(40, 44, 9, "x")
    L.ground(46, 49, 11).put(48, 10, "G")
    out.append(L)
    # boss
    out.append(boss_arena("Kum Kurdu", "worm"))
    return out
