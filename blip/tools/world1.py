"""World 1 - Yeşil Vadi: running, jumping, spikes, wall jumps, saws, clouds."""
from lvl import Level, boss_arena


def levels():
    out = []

    # 1-1: gaps and steps, a cloud with the star above a pit
    L = Level("İlk Adım", 36, 12, 7.0)
    L.ground(0, 7, 11).ground(11, 16, 11).fill(13, 10, 16, 10).fill(15, 9, 16, 9)
    L.ground(20, 25, 11).fill(24, 9, 25, 10).ground(28, 35, 8)
    L.row(18, 20, 7, "-").put(19, 5, "s")
    L.put(1, 10, "P").put(31, 7, "G")
    out.append(L)

    # 1-2: spikes, a low hop under ceiling spikes
    L = Level("Dikenler", 40, 12, 8.0)
    L.ground(0, 39, 11)
    L.fill(7, 10, 9, 10).fill(8, 9, 9, 9)
    L.row(12, 13, 10, "^")
    L.fill(16, 11, 18, 11, ".")
    L.row(21, 26, 3, "#").row(21, 26, 4, "v").row(23, 24, 10, "^")
    L.row(29, 31, 10, "^").put(30, 8, "s")
    L.fill(35, 9, 39, 10).put(37, 8, "G")
    L.put(1, 10, "P")
    out.append(L)

    # 1-3: wall-jump chimney, optional star past a single-wall climb
    L = Level("Duvar Dansı", 24, 18, 7.0)
    L.ground(0, 23, 16)
    L.col(9, 4, 13).col(13, 2, 15)
    L.fill(0, 4, 8, 4)
    L.row(14, 23, 15, "^")
    L.row(16, 19, 6, "-").put(18, 4, "s")
    L.put(2, 15, "P").put(2, 3, "G")
    out.append(L)

    # 1-4: static saws: jump over, hop under, thread between
    L = Level("Testere Vadisi", 44, 13, 9.5)
    L.ground(0, 8, 11).put(5, 10, "*")
    L.ground(12, 17, 11).put(10, 7, "*")
    L.fill(15, 9, 17, 10)
    L.ground(20, 30, 11).put(20, 6, "*").put(25, 10, "O")
    L.fill(29, 9, 30, 10)
    L.ground(34, 43, 11).put(32, 6, "*").put(32, 11, "*")
    L.fill(38, 8, 43, 10).put(36, 10, "*").put(41, 7, "G")
    L.put(18, 7, "s")
    L.put(1, 10, "P")
    out.append(L)

    # 1-5: cloud islands over a spike floor; drop through for the star
    L = Level("Bulut Adaları", 42, 15, 8.0)
    L.ground(0, 4, 10).row(0, 41, 14, "^")
    L.row(7, 9, 9, "-").row(12, 14, 9, "-").row(12, 14, 11, "-").put(13, 10, "s")
    L.row(17, 19, 7, "-").row(22, 24, 9, "-").put(23, 7, "*")
    L.row(27, 29, 7, "-").row(27, 29, 10, "-").put(28, 9, "*")
    L.row(32, 34, 8, "-")
    L.ground(37, 41, 9).put(39, 8, "G")
    L.put(2, 9, "P")
    out.append(L)

    # 1-6: climb a single wall next to a spiked wall
    # hold toward the wall and jump to climb it; a ledge with a flag halfway up
    L = Level("Tek Duvar", 22, 22, 10.5)
    L.ground(0, 21, 20)
    L.col(6, 2, 15).put(6, 1, "^").col(7, 8, 12, ">")
    L.col(11, 4, 19)
    L.row(9, 10, 13, "-")
    L.row(12, 21, 19, "^")
    L.fill(12, 10, 21, 10).put(19, 9, "G")
    L.put(8, 8, "s")
    L.put(2, 19, "P")
    out.append(L)

    # 1-7: orbiting blades over the path
    L = Level("Dönen Bıçaklar", 44, 13, 8.5)
    L.ground(0, 43, 11)
    L.orbit(9, 8, 2.0, 1.8)
    L.fill(14, 9, 16, 10).orbit(15, 8, 2.4, -1.6, 0.5)
    L.fill(19, 11, 22, 12, ".")
    L.fill(25, 8, 27, 10).orbit(26, 6, 2.2, 2.0, 0.25)
    L.orbit(33, 8, 2.5, -1.5, 0.0, big=True)
    L.put(26, 5, "s")
    L.fill(39, 9, 43, 10).put(41, 8, "G")
    L.put(1, 10, "P")
    out.append(L)

    # 1-8: valley finale: chimney, blade over a bridge, clouds over spikes
    L = Level("Vadi Finali", 52, 16, 14.0)
    L.ground(0, 6, 14).put(2, 13, "P")
    L.ground(9, 11, 12).put(10, 9, "*")
    L.ground(12, 18, 14)
    L.col(13, 2, 12).put(13, 1, "^").col(17, 5, 13)
    L.put(15, 3, "s")
    L.fill(17, 5, 25, 5).orbit(22, 3, 1.8, 1.7)
    L.ground(26, 31, 12).put(28, 11, "*")
    L.row(32, 41, 15, "^")
    L.row(33, 35, 10, "-").row(38, 40, 9, "-").orbit(39, 6, 1.8, -2.0)
    L.ground(42, 51, 10).row(45, 46, 9, "^")
    L.fill(48, 8, 51, 9).put(50, 7, "G")
    out.append(L)
    # 1-9: a road of clouds over a spike bed
    L = Level("Bulut Yolu", 44, 14, 9.5)
    L.ground(0, 5, 12).put(2, 11, "P")
    L.row(6, 37, 13, "^")
    L.row(8, 10, 10, "-").row(13, 15, 8, "-").row(18, 20, 10, "-")
    L.row(23, 25, 8, "-").orbit(24, 4, 1.5, 1.6)
    L.row(28, 30, 9, "-").row(33, 35, 7, "-").put(34, 4, "s")
    L.ground(38, 43, 9).put(41, 8, "G")
    out.append(L)

    # 1-10: a garden of blades
    L = Level("Testere Bahçesi", 46, 12, 10.0)
    L.ground(0, 45, 10).put(1, 9, "P")
    L.put(8, 9, "*")
    L.fill(13, 8, 14, 9)
    L.orbit(19, 6, 1.8, 1.6)
    L.row(23, 24, 9, "^")
    L.fill(27, 7, 29, 9).put(28, 5, "s")
    L.saw([(32, 9), (37, 9)], 3.0)
    L.fill(41, 8, 45, 9).put(43, 7, "G")
    out.append(L)

    # 1-11: chimney with thorns on one side
    L = Level("Dikenli Baca", 24, 20, 5.0)
    L.ground(0, 23, 18).put(2, 17, "P")
    L.col(6, 5, 15).col(10, 2, 17).col(5, 5, 15, "<")
    L.col(9, 9, 10, "<")
    L.row(1, 5, 4, "#").put(3, 3, "G")
    L.put(8, 1, "s")
    out.append(L)

    # 1-12: the long road home: gaps, clouds, a blade and a wall to climb
    L = Level("Vadi Yolculuğu", 58, 16, 13.0)
    L.ground(0, 6, 14).put(2, 13, "P")
    L.row(7, 57, 15, "^")
    L.ground(10, 13, 13)
    L.row(16, 18, 11, "-")
    L.ground(21, 25, 12).orbit(23, 8, 1.6, 1.8)
    L.row(28, 30, 10, "-").row(33, 35, 8, "-").put(34, 5, "s")
    L.ground(38, 57, 11).row(41, 42, 10, "^")
    L.fill(45, 6, 57, 10).put(54, 5, "G")
    L.wp((22, 11), (34, 7), (43, 10))
    out.append(L)
    # boss
    out.append(boss_arena("Zehir Kütlesi", "slime"))
    return out
