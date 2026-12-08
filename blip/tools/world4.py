"""World 4 - Mantar Mağarası: lava, fireball cannons, rising lava."""
from lvl import Level, boss_arena


def levels():
    out = []

    # 4-1: islands in a lava lake
    L = Level("Lav Gölü", 44, 12, 8.5)
    L.fill(6, 10, 43, 11, "L")
    L.ground(0, 5, 10).put(2, 9, "P")
    for (x, top) in [(9, 9), (14, 8), (19, 9), (24, 7), (29, 8), (33, 9)]:
        L.fill(x, top, x + 1, 11)
    L.put(30, 5, "*").put(22, 6, "s")
    L.ground(37, 43, 9).put(41, 8, "G")
    out.append(L)

    # 4-2: fireball cannons
    L = Level("Ateş Topları", 44, 12, 9.0)
    L.ground(0, 43, 10).put(1, 9, "P")
    L.cannon(14, 9, "l", 1.6)
    L.fill(18, 8, 21, 9).fill(24, 8, 24, 9).cannon(24, 7, "l", 1.8)
    L.fill(28, 0, 36, 2).cannon(30, 3, "d", 1.6).cannon(33, 3, "d", 1.6, 0.5)
    L.put(32, 7, "s")
    L.fill(39, 8, 43, 9).put(41, 7, "G")
    out.append(L)

    # 4-3: climb before the lava catches you
    L = Level("Yükselen Lav", 22, 30, 14.5)
    L.ground(0, 21, 28).put(3, 27, "P")
    L.rlava(31, 0.9, 1.0, 3)
    L.row(6, 9, 26, "#").row(12, 15, 24, "#").row(17, 21, 22, "#")
    L.col(17, 12, 19).col(21, 4, 21)
    L.row(12, 16, 12, "#")
    L.row(6, 9, 10, "#").row(1, 4, 8, "#").row(5, 8, 6, "#").row(11, 14, 4, "#")
    L.fill(15, 2, 21, 2).put(18, 1, "G")
    L.orbit(9, 17, 1.5, 1.6)
    L.put(1, 4, "s")
    L.wp((19, 21), (14, 11), (7, 9), (2, 7), (6, 5), (12, 3))
    out.append(L)

    # 4-4: springs over lava
    L = Level("Mantar Merdiven", 40, 16, 7.5)
    L.fill(5, 14, 39, 15, "L")
    L.ground(0, 4, 14).put(2, 13, "P")
    L.fill(7, 13, 8, 15).put(7, 12, "o")
    L.row(10, 14, 8, "#")
    L.fill(17, 12, 18, 15).put(17, 11, "o")
    L.row(20, 24, 7, "#").row(20, 24, 3, "#").row(20, 24, 4, "v").put(22, 5, "s")
    L.fill(27, 13, 28, 15).put(28, 12, "o")
    L.fill(31, 8, 39, 15).put(37, 7, "G")
    L.cannon(39, 7, "l", 2.0)
    L.put(37, 7, "G")
    out.append(L)

    # 4-5: crossfire chimney
    L = Level("Çapraz Ateş", 24, 20, 8.0)
    L.ground(0, 23, 18).put(2, 17, "P")
    L.col(9, 3, 15).col(13, 3, 17)
    L.put(9, 12, ".").cannon(9, 12, "r", 2.0, 0.0)
    L.put(13, 9, ".").cannon(13, 9, "l", 2.0, 0.33)
    L.put(9, 6, ".").cannon(9, 6, "r", 2.0, 0.66)
    L.fill(14, 3, 23, 3).put(21, 2, "G")
    L.put(11, 1, "s")
    out.append(L)

    # 4-6: lava river ferry
    L = Level("Lav Nehri", 48, 14, 15.0)
    L.fill(5, 12, 43, 13, "L")
    L.ground(0, 4, 10).put(2, 9, "P")
    L.plat([(6, 9), (14, 9)], 3, 2.5)
    L.plat([(18, 10), (18, 5)], 3, 2.0, 0.72)
    L.fill(21, 5, 22, 11, "#")  # stone pillar in the lava: the checkpoint
    L.plat([(23, 5), (30, 5)], 3, 3.0, 1.86)
    L.plat([(33, 6), (33, 10)], 3, 2.5, 0.75)
    L.ground(38, 47, 9).cannon(47, 8, "l", 2.2)
    L.put(26, 3, "s").put(44, 8, "G")
    L.wp((15, 8), (19, 4), (28, 4))
    out.append(L)

    # 4-7: escape - rising lava, crumbling ledges
    L = Level("Kaçış", 40, 26, 12.0)
    L.ground(0, 39, 24).put(2, 23, "P")
    L.rlava(27, 1.0, 0.8, 3)
    L.row(5, 7, 22, "x").row(9, 11, 20, "x").row(13, 15, 18, "x")
    L.row(17, 24, 18, "#")
    L.col(21, 8, 16).col(25, 6, 17)
    L.row(17, 20, 8, "x")
    L.row(12, 14, 6, "#").row(6, 9, 4, "#")
    L.fill(0, 2, 4, 2).put(2, 1, "G")
    L.saw([(9, 13), (16, 13)], 3.0)
    L.orbit(10, 7, 1.3, 1.8)
    L.put(27, 10, "s")
    L.wp((10, 19), (18, 17), (23, 17), (19, 7), (13, 5), (7, 3))
    out.append(L)

    # 4-8: the last crystal
    L = Level("Son Kristal", 60, 18, 14.5)
    L.fill(6, 15, 59, 17, "L")
    L.ground(0, 5, 14).put(2, 13, "P")
    L.fill(8, 13, 9, 17).fill(13, 12, 14, 17).fill(17, 13, 18, 17)
    L.fill(20, 14, 21, 17).put(21, 13, "o")
    L.fill(24, 13, 24, 17).cannon(24, 12, "l", 1.8)
    L.row(22, 28, 9, "#").saw([(22, 8), (28, 8)], 3.0)
    L.row(29, 36, 9, "x").orbit(33, 6, 1.6, -1.8)
    L.put(31, 5, "s")
    L.fill(37, 9, 40, 17)
    L.row(43, 45, 7, "#").orbit(46, 4, 1.2, 2.0)
    L.row(48, 50, 5, "#")
    L.fill(53, 3, 59, 17).put(57, 2, "G")
    out.append(L)
    # 4-9: stepping stones across a lava river, a cannon guarding the far bank
    L = Level("Lav Köprüsü", 46, 12, 9.5)
    L.fill(5, 10, 38, 11, "L")
    L.ground(0, 4, 9).put(2, 8, "P")
    L.fill(7, 9, 9, 11)
    L.fill(12, 8, 14, 11).cannon(14, 7, "l", 2.2)
    L.fill(17, 9, 19, 11)
    L.row(22, 27, 9, "x")
    L.fill(30, 8, 32, 11).put(31, 5, "s")
    L.fill(35, 9, 36, 11).orbit(36, 5, 1.5, 1.6)
    L.ground(39, 45, 8).cannon(45, 7, "l", 2.4)
    L.put(42, 7, "G")
    out.append(L)

    # 4-10: climb the well before the lava does
    L = Level("Lav Kuyusu", 20, 28, 12.0)
    L.ground(0, 19, 26).put(3, 25, "P")
    L.rlava(29, 0.7, 2.0, 3)
    L.row(6, 9, 24, "-").row(11, 14, 22, "-").row(15, 18, 20, "#")
    L.row(10, 13, 18, "-").row(5, 8, 16, "-").row(1, 4, 14, "#")
    L.row(5, 8, 12, "-").row(10, 13, 10, "-").row(14, 18, 8, "#")
    L.row(9, 12, 6, "-").row(3, 7, 4, "#").put(5, 3, "G")
    L.put(17, 5, "s")
    L.wp((16, 19), (2, 13), (16, 7), (5, 3))
    out.append(L)

    # 4-11: rings of fire - springs and spinning blades over lava
    L = Level("Ateş Halkaları", 44, 16, 8.5)
    L.fill(5, 14, 43, 15, "L")
    L.ground(0, 4, 13).put(2, 12, "P")
    L.fill(7, 12, 8, 15).put(8, 11, "o")
    L.row(11, 15, 7, "-")
    L.fill(18, 11, 20, 15).orbit(19, 7, 1.5, 1.6)
    L.orbit(22, 8, 1.6, -1.8)
    L.fill(25, 11, 27, 15).put(27, 10, "o")
    L.row(30, 34, 6, "-").put(32, 3, "s")
    L.ground(37, 43, 9).put(41, 8, "G")
    out.append(L)

    # 4-12: the volcano - fire rain, a spring jump and falling stones
    L = Level("Volkan", 56, 16, 11.0)
    L.fill(5, 14, 55, 15, "L")
    L.ground(0, 4, 12).put(2, 11, "P")
    L.row(5, 11, 12, "x")
    L.fill(13, 11, 15, 15)
    L.row(18, 30, 11, "#").fill(18, 0, 30, 2)
    L.cannon(21, 3, "d", 1.8).cannon(26, 3, "d", 1.8, 0.5)
    L.put(24, 8, "s")
    L.row(33, 37, 9, "-").orbit(35, 5, 1.2, 1.6)
    L.put(41, 9, "x").put(44, 9, "x")
    L.fill(47, 10, 55, 15).cannon(55, 9, "l", 2.4)
    L.put(52, 9, "G")
    out.append(L)
    # boss
    out.append(boss_arena("Magma Lordu", "lava"))
    return out
