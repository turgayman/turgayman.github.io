#!/usr/bin/env python3
"""Stick Kung Fu Fight 3D: online relay.

The game already plays in lockstep between two phones (the same code runs the Wi-Fi duel and
co-op). Online, the two phones cannot reach each other directly, so both connect here over a
WebSocket and this server passes their binary messages across. It never looks inside them.

Control messages are JSON text frames:
  client -> server
    {"op": "host", "v": 2}              open a room, get a 4-letter code to tell a friend
    {"op": "join", "code": "KXRT", "v": 2}
    {"op": "quick", "v": 2}             pair with the next stranger who also asks
    {"op": "score", "name": "...", "wave": 12, "theme": 3}   Hayatta Kalma result
    {"op": "top"}                       this week's survival board
  server -> client
    {"op": "room", "code": "KXRT"}
    {"op": "paired", "host": true|false}
    {"op": "left"}                      the other phone went away
    {"op": "error", "reason": "no_room" | "full" | "version" | "bad"}
    {"op": "rank", "rank": 3, "week": "2026-W50"}
    {"op": "board", "week": "2026-W50", "theme": 2, "top": [{"name": ..., "wave": ...}, ...]}
Binary frames are relayed to the room partner as they are.

Run:  python3 relay.py  (PORT env, default 8080; DATA env, default ./data)
"""

import asyncio
import datetime
import http
import json
import logging
import os
import sys
import random
import time

from websockets.asyncio.server import serve

VERSION = 2
PORT = int(os.environ.get("PORT", "8080"))
DATA = os.environ.get("DATA", os.path.join(os.path.dirname(os.path.abspath(__file__)), "data"))
MAX_FRAME = 4096
MAX_RATE = 240  # frames per second per client (the game sends ~60-120)
ROOM_TTL = 15 * 60  # an unanswered room code expires
CODE_CHARS = "ABCDEFGHJKLMNPRSTUVYZ"  # no I/O/Q/W/X: easy to read aloud
BOARD_SIZE = 50
THEMES = 5

rooms = {}  # code -> Room
waiting = None  # Client waiting for a quick match
boards = {}  # week -> list of {"name", "wave", "t"}


class Client:
    def __init__(self, ws):
        self.ws = ws
        self.room = None
        self.partner = None
        self.frames = 0
        self.window = time.monotonic()


class Room:
    def __init__(self, code, host):
        self.code = code
        self.host = host
        self.guest = None
        self.t = time.monotonic()


def week_id(now=None):
    d = now or datetime.date.today()
    y, w, _ = d.isocalendar()
    return "%d-W%02d" % (y, w)


def week_theme(now=None):
    """The chapter whose look this week's survival event uses: the same rule as the game."""
    d = now or datetime.date.today()
    y, w, _ = d.isocalendar()
    return (y * 53 + w) % THEMES


def load_boards():
    try:
        with open(os.path.join(DATA, "boards.json"), encoding="utf-8") as f:
            boards.update(json.load(f))
    except (OSError, ValueError):
        pass


def save_boards():
    os.makedirs(DATA, exist_ok=True)
    keep = sorted(boards.keys())[-4:]  # the last four weeks are plenty
    for k in list(boards.keys()):
        if k not in keep:
            del boards[k]
    tmp = os.path.join(DATA, "boards.json.tmp")
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(boards, f, ensure_ascii=False)
    os.replace(tmp, os.path.join(DATA, "boards.json"))


def clean_name(s):
    s = "".join(ch for ch in str(s)[:16] if ch.isalnum() or ch in " -_.")
    return s.strip() or "Ninja"


async def say(c, **msg):
    try:
        await c.ws.send(json.dumps(msg, ensure_ascii=False))
    except Exception:
        pass


def new_code():
    for _ in range(200):
        code = "".join(random.choice(CODE_CHARS) for _ in range(4))
        if code not in rooms:
            return code
    raise RuntimeError("no free room codes")


def expire_rooms():
    now = time.monotonic()
    for code, r in list(rooms.items()):
        if r.guest is None and now - r.t > ROOM_TTL:
            del rooms[code]


async def pair(host, guest):
    host.partner = guest
    guest.partner = host
    await say(host, op="paired", host=True)
    await say(guest, op="paired", host=False)


async def leave(c):
    global waiting
    if waiting is c:
        waiting = None
    if c.room is not None:
        rooms.pop(c.room.code, None)
        c.room = None
    p = c.partner
    c.partner = None
    if p is not None:
        p.partner = None
        p.room = None
        await say(p, op="left")


async def control(c, msg):
    global waiting
    op = msg.get("op")
    if op in ("host", "join", "quick"):
        if int(msg.get("v", 0)) != VERSION:
            await say(c, op="error", reason="version")
            return
        await leave(c)
    if op == "host":
        expire_rooms()
        r = Room(new_code(), c)
        rooms[r.code] = r
        c.room = r
        await say(c, op="room", code=r.code)
    elif op == "join":
        code = str(msg.get("code", "")).upper().strip()
        r = rooms.get(code)
        if r is None:
            await say(c, op="error", reason="no_room")
        elif r.guest is not None:
            await say(c, op="error", reason="full")
        else:
            r.guest = c
            c.room = r
            del rooms[code]  # one game per code
            r.host.room = None
            c.room = None
            await pair(r.host, c)
    elif op == "quick":
        if waiting is None or waiting is c:
            waiting = c
        else:
            h = waiting
            waiting = None
            await pair(h, c)
    elif op == "score":
        wave = int(msg.get("wave", 0))
        if wave <= 0 or wave > 999:
            return
        wk = week_id()
        b = boards.setdefault(wk, [])
        name = clean_name(msg.get("name", ""))
        # one line per name: keep its best
        old = next((e for e in b if e["name"] == name), None)
        if old is None:
            b.append({"name": name, "wave": wave, "t": int(time.time())})
        elif wave > old["wave"]:
            old["wave"] = wave
            old["t"] = int(time.time())
        b.sort(key=lambda e: (-e["wave"], e["t"]))
        del b[200:]
        rank = next((i + 1 for i, e in enumerate(b) if e["name"] == name), 0)
        save_boards()
        await say(c, op="rank", rank=rank, week=wk)
    elif op == "top":
        wk = week_id()
        top = [{"name": e["name"], "wave": e["wave"]} for e in boards.get(wk, [])[:BOARD_SIZE]]
        await say(c, op="board", week=wk, theme=week_theme(), top=top)
    else:
        await say(c, op="error", reason="bad")


async def handler(ws):
    c = Client(ws)
    try:
        async for frame in ws:
            now = time.monotonic()
            if now - c.window >= 1.0:
                c.window = now
                c.frames = 0
            c.frames += 1
            if c.frames > MAX_RATE or len(frame) > MAX_FRAME:
                continue  # drop floods quietly
            if isinstance(frame, bytes):
                p = c.partner
                if p is not None:
                    try:
                        await p.ws.send(frame)
                    except Exception:
                        pass
                continue
            try:
                msg = json.loads(frame)
            except ValueError:
                continue
            if isinstance(msg, dict):
                await control(c, msg)
    except Exception:
        pass
    finally:
        await leave(c)


def health(connection, request):
    # plain HTTP for the host's health checks; WebSocket upgrades go on to the handler
    if request.headers.get("Upgrade", "").lower() != "websocket":
        return connection.respond(http.HTTPStatus.OK, "ok\n")
    return None


async def main():
    load_boards()
    async with serve(handler, "0.0.0.0", PORT, process_request=health, max_size=MAX_FRAME,
                     ping_interval=20, ping_timeout=20):
        print("stick3d relay on port %d" % PORT, flush=True)
        await asyncio.get_running_loop().create_future()


def delete_name(name):
    """python3 relay.py --delete NAME : removes a nickname from every stored board (privacy requests)."""
    load_boards()
    n = 0
    for wk in boards:
        before = len(boards[wk])
        boards[wk] = [e for e in boards[wk] if e["name"] != name]
        n += before - len(boards[wk])
    save_boards()
    print("removed %d entries for %r" % (n, name))


if __name__ == "__main__":
    # no connection logs: IP addresses are never written anywhere
    logging.getLogger("websockets").setLevel(logging.CRITICAL)
    if len(sys.argv) == 3 and sys.argv[1] == "--delete":
        delete_name(sys.argv[2])
    else:
        asyncio.run(main())
