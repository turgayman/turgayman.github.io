"""World 3 - Buzul Tepeleri: slippery ice, falling icicles, moving platforms."""
from lvl import Level, boss_arena


def levels():
    out = []

    # 3-1: slippery floors
    L = Level("Kaygan Zemin", 44, 12, 8.5)
    L.ground(0, 5, 10).put(2, 9, "P")
    L.fill(6, 10, 15, 11, "=")
    L.ground(19, 22, 10)
    L.fill(23, 10, 34, 11, "=").row(27, 28, 9, "^").put(28, 6, "s")
    L.ground(37, 43, 9).put(41, 8, "G")
    out.append(L)

    # 3-2: icicles drop as you pass - keep moving
    L = Level("Sarkıtlar", 44, 12, 8.5)
    L.fill(0, 0, 43, 2)
    L.ground(0, 43, 10).put(1, 9, "P")
    for x in [8, 12, 16, 19, 24, 27, 30, 35, 38]:
        L.put(x, 3, "i")
    L.row(14, 15, 9, "^").put(22, 9, "^").row(31, 32, 9, "^")
    L.fill(24, 10, 29, 10, "=")
    L.put(33, 6, "s")
    L.put(41, 9, "G")
    out.append(L)

    # 3-3: moving platforms over spikes
    L = Level("Yüzen Platformlar", 44, 14, 16.5)
    L.ground(0, 4, 9).put(2, 8, "P")
    L.row(5, 35, 13, "^")
    L.plat([(6, 9), (12, 9)], 3, 2.0)
    L.plat([(15, 11), (15, 5)], 3, 2.0, 1.0)
    L.row(18, 19, 5, "#")  # resting ledge with the checkpoint
    L.plat([(20, 5), (27, 5)], 3, 2.5, 13 / 7)
    L.orbit(24, 8, 1.5, 1.8)
    L.plat([(30, 6), (30, 11)], 3, 2.5, 1.5)
    L.put(17, 3, "s")
    L.ground(36, 43, 9).put(40, 8, "G")
    L.wp((13, 8), (16, 10), (16, 4), (21, 4), (28, 4))
    out.append(L)

    # 3-4: ice chimney
    L = Level("Buz Duvarı", 24, 20, 7.5)
    L.ground(0, 23, 18).put(2, 17, "P")
    L.col(8, 3, 15, "=").col(12, 5, 17, "=")
    L.col(11, 9, 10, "<")
    L.row(10, 11, 17, "^")
    L.fill(13, 5, 23, 5).put(21, 4, "G")
    L.put(10, 1, "s")
    out.append(L)

    # 3-5: low corridor with icicles and blades
    L = Level("Sarkıt Koridoru", 46, 12, 9.0)
    L.fill(0, 0, 45, 4)
    L.ground(0, 45, 10).put(1, 9, "P")
    L.fill(10, 10, 20, 10, "=")
    for x in [8, 13, 17, 36, 39]:
        L.put(x, 5, "i")
    L.saw([(22, 9), (28, 9)], 3.0).put(25, 7, "s")
    L.row(30, 33, 5, "v").row(31, 32, 9, "^")
    L.put(43, 9, "G")
    out.append(L)

    # 3-6: elevators
    L = Level("Asansör", 26, 22, 10.5)
    L.ground(0, 25, 20).row(6, 25, 19, "^").put(2, 19, "P")
    L.plat([(6, 18), (6, 11)], 3, 2.5)
    L.row(10, 12, 11, "#")
    L.plat([(14, 12), (14, 5)], 3, 3.0, 0.5)
    L.saw([(13, 8), (18, 8)], 2.0)
    L.fill(19, 5, 25, 5).put(23, 4, "G")
    L.put(4, 9, "s")
    out.append(L)

    # 3-7: skating - ice runs over wide gaps
    L = Level("Buz Pateni", 52, 12, 10.0)
    L.ground(0, 4, 10).put(2, 9, "P")
    L.fill(5, 10, 14, 11, "=")
    L.fill(19, 10, 26, 11, "=").put(23, 9, "^")
    L.fill(30, 10, 36, 11, "=")
    L.put(38, 6, "*")
    L.put(16, 7, "s")
    L.ground(41, 51, 10).put(48, 9, "G")
    out.append(L)

    # 3-8: glacier finale
    L = Level("Buzul Finali", 54, 18, 14.0)
    L.ground(0, 5, 16).put(2, 15, "P")
    L.fill(6, 16, 15, 17, "=").fill(6, 10, 15, 11)
    for x in [8, 11, 14]:
        L.put(x, 12, "i")
    L.ground(16, 21, 16)
    L.col(17, 4, 14).col(21, 6, 17)
    L.put(19, 2, "s")
    L.row(22, 36, 17, "^")
    L.plat([(22, 6), (30, 6)], 3, 2.5)
    L.plat([(33, 13), (33, 6)], 3, 2.5, 13 / 7)
    L.fill(36, 2, 40, 3).put(37, 4, "i").put(39, 4, "i")
    L.ground(37, 53, 9).put(51, 8, "G")
    out.append(L)
    # 3-9: sledging - long ice runs with falling icicles
    L = Level("Buz Kızağı", 50, 12, 9.5)
    L.fill(0, 0, 49, 1)
    L.ground(0, 4, 10).put(2, 9, "P")
    L.fill(5, 10, 16, 11, "=")
    L.fill(20, 10, 30, 11, "=").put(25, 9, "^")
    L.fill(34, 10, 40, 11, "=")
    for x in [10, 14, 24, 28, 37]:
        L.put(x, 2, "i")
    L.put(36, 6, "s")
    L.ground(44, 49, 10).put(47, 9, "G")
    out.append(L)

    # 3-10: a hanging bridge of moving platforms
    L = Level("Asılı Köprü", 40, 14, 10.0)
    L.ground(0, 4, 9).put(2, 8, "P")
    L.row(5, 35, 13, "^")
    L.plat([(6, 9), (12, 9)], 3, 2.0)
    L.row(16, 18, 9, "#").put(17, 6, "s")
    L.plat([(20, 9), (20, 5)], 3, 2.0)
    L.row(24, 26, 5, "#")
    L.plat([(28, 6), (32, 6)], 3, 2.0, 1.0)
    L.ground(36, 39, 9).put(38, 8, "G")
    L.wp((17, 8), (25, 4))
    out.append(L)

    # 3-11: zig-zag up clouds and ice ledges
    L = Level("Buz Merdiveni", 26, 22, 6.0)
    L.ground(0, 25, 20).put(2, 19, "P")
    L.row(9, 25, 19, "^")
    L.fill(8, 0, 20, 1)
    L.row(5, 8, 18, "-").row(10, 13, 16, "-").row(15, 18, 14, "=")
    L.row(20, 23, 12, "-").row(15, 18, 10, "=").row(9, 12, 8, "-")
    L.put(11, 2, "i").put(17, 2, "i")
    L.row(2, 6, 6, "#").put(4, 5, "G")
    L.put(22, 9, "s")
    out.append(L)

    # 3-12: ice bridges, a lift and a blade
    L = Level("Buz Köprüleri", 52, 14, 12.0)
    L.ground(0, 5, 11).put(2, 10, "P")
    L.row(6, 42, 13, "^")
    L.fill(6, 11, 13, 12, "=").put(10, 10, "^")
    L.fill(16, 11, 18, 12, "=").fill(21, 10, 23, 12, "=")
    L.fill(26, 9, 31, 12, "=").orbit(28, 5, 1.4, 1.7)
    L.row(33, 35, 7, "-")
    L.row(37, 40, 5, "#").put(38, 4, "s")
    L.fill(43, 8, 51, 13).put(49, 7, "G")
    L.wp((38, 4))
    out.append(L)
    # boss
    out.append(boss_arena("Kraliçe Arı", "bee"))
    return out
