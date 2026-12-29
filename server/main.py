from __future__ import annotations

import asyncio
import re
import os
from collections import deque
import json
import secrets
import sqlite3
import string
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

from fastapi import FastAPI, Header, HTTPException


APP_DIR = Path(__file__).resolve().parent
TEST = os.getenv("DIVKUB_ENV", "production") == "test"
DB_PATH = Path(os.getenv("DIVKUB_DATA", APP_DIR)) / ("rps_test.db" if TEST else "rps_online.db")
CATALOG = json.loads((APP_DIR / "rules.json").read_text())
EPOCH = secrets.token_hex(12)
PROTOCOL = 7
TOKEN_BYTES = 24
FRIEND_CODE_LEN = 7
MATCH_RECONNECT_SECONDS = 60
INVITE_TTL_SECONDS = 120

app = FastAPI(title="RPS Duel Online", version="7")


def db_connect() -> sqlite3.Connection:
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn


def init_db() -> None:
    with db_connect() as conn:
        conn.executescript(
            """
            PRAGMA journal_mode=WAL;
            CREATE TABLE IF NOT EXISTS users (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                token TEXT NOT NULL UNIQUE,
                username TEXT NOT NULL,
                friend_code TEXT NOT NULL UNIQUE,
                created_at REAL NOT NULL
            );
            CREATE TABLE IF NOT EXISTS friendships (
                user_low INTEGER NOT NULL,
                user_high INTEGER NOT NULL,
                status TEXT NOT NULL,
                requested_by INTEGER NOT NULL,
                updated_at REAL NOT NULL,
                PRIMARY KEY(user_low, user_high)
            );
            CREATE TABLE IF NOT EXISTS match_history (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                match_id TEXT NOT NULL,
                player_one_id INTEGER NOT NULL,
                player_two_id INTEGER NOT NULL,
                mode TEXT NOT NULL,
                winner_id INTEGER,
                ended_at REAL NOT NULL
            );
            """
        )


def clean_username(raw: Any) -> str:
    text = str(raw or "Player").strip()
    text = " ".join(text.split())
    if len(text) < 2:
        text = "Player"
    return text[:24]


def make_friend_code() -> str:
    alphabet = string.ascii_uppercase + string.digits
    while True:
        code = "".join(secrets.choice(alphabet) for _ in range(FRIEND_CODE_LEN))
        with db_connect() as conn:
            found = conn.execute(
                "SELECT 1 FROM users WHERE friend_code = ?", (code,)
            ).fetchone()
        if not found:
            return code


def get_or_create_user(token: str | None, username: str) -> dict[str, Any]:
    if token:
        with db_connect() as conn:
            row = conn.execute(
                "SELECT id, token, username, friend_code FROM users WHERE token = ?",
                (token,),
            ).fetchone()
        if row:
            return dict(row)

    new_token = secrets.token_urlsafe(TOKEN_BYTES)
    friend_code = make_friend_code()
    username = clean_username(username)
    with db_connect() as conn:
        cur = conn.execute(
            "INSERT INTO users(token, username, friend_code, created_at) VALUES (?, ?, ?, ?)",
            (new_token, username, friend_code, time.time()),
        )
        user_id = int(cur.lastrowid)
    return {
        "id": user_id,
        "token": new_token,
        "username": username,
        "friend_code": friend_code,
    }


def user_public(user_id: int) -> dict[str, Any] | None:
    with db_connect() as conn:
        row = conn.execute(
            "SELECT id, username, friend_code FROM users WHERE id = ?", (user_id,)
        ).fetchone()
    return dict(row) if row else None


def friend_pair(a: int, b: int) -> tuple[int, int]:
    return (a, b) if a < b else (b, a)


@dataclass
class QueueEntry:
    user_id: int
    mode: str
    setup: dict[str, Any]
    joined_at: float = field(default_factory=time.time)


@dataclass
class Invite:
    invite_id: str
    sender_id: int
    receiver_id: int
    mode: str
    sender_setup: dict[str, Any]
    created_at: float = field(default_factory=time.time)


@dataclass
class Room:
    match_id: str
    mode: str
    seed: int
    players: dict[int, int]
    setups: dict[int, dict[str, Any]]
    turn: int = 1
    hidden_actions: dict[int, list[dict[str, Any]]] = field(
        default_factory=lambda: {1: [], 2: []}
    )
    ready_meta: dict[int, dict[str, Any]] = field(default_factory=dict)
    event_seq: int = 0
    stage: str = "deck"
    confirmed: set[int] = field(default_factory=set)
    reports: dict = field(default_factory=dict)
    used: set = field(default_factory=set)
    special_pending: bool = False

    def seat_for(self, user_id: int) -> int | None:
        for seat, uid in self.players.items():
            if uid == user_id:
                return seat
        return None

    def other_seat(self, seat: int) -> int:
        return 2 if seat == 1 else 1

    def next_seq(self) -> int:
        self.event_seq += 1
        return self.event_seq


class OnlineState:
    def __init__(self) -> None:
        self.connections: dict[int, float] = {}
        self.queues: dict[str, list[QueueEntry]] = {"normal": [], "rush": []}
        self.rooms: dict[str, Room] = {}
        self.user_room: dict[int, str] = {}
        self.invites: dict[str, Invite] = {}
        self.lock = asyncio.Lock()

    async def send(self, user_id: int, payload: dict[str, Any]) -> bool:
        box = boxes.get(user_id)
        if box is None:
            return False
        box.cursor += 1
        box.events.append(dict(payload, _http_event_id=box.cursor))
        return True

    async def send_room(self, room: Room, payload: dict[str, Any]) -> None:
        for user_id in room.players.values():
            await self.send(user_id, payload)

    async def send_friend_lists(self, *user_ids: int) -> None:
        for uid in set(user_ids):
            if uid in self.connections:
                await self.send(uid, build_friend_list(uid))


state = OnlineState()


def build_friend_list(user_id: int) -> dict[str, Any]:
    with db_connect() as conn:
        rows = conn.execute(
            """
            SELECT user_low, user_high, status, requested_by
            FROM friendships
            WHERE user_low = ? OR user_high = ?
            ORDER BY updated_at DESC
            """,
            (user_id, user_id),
        ).fetchall()

    friends: list[dict[str, Any]] = []
    incoming: list[dict[str, Any]] = []
    outgoing: list[dict[str, Any]] = []
    for row in rows:
        other_id = int(row["user_high"] if row["user_low"] == user_id else row["user_low"])
        other = user_public(other_id)
        if other is None:
            continue
        other["online"] = other_id in state.connections
        if row["status"] == "accepted":
            friends.append(other)
        elif int(row["requested_by"]) == user_id:
            outgoing.append(other)
        else:
            incoming.append(other)
    return {
        "type": "friend_list",
        "friends": friends,
        "incoming": incoming,
        "outgoing": outgoing,
    }


async def create_room(
    player_one_id: int,
    player_two_id: int,
    mode: str,
    p1_setup: dict[str, Any],
    p2_setup: dict[str, Any],
) -> Room:
    match_id = secrets.token_hex(8)
    room = Room(
        match_id=match_id,
        mode=mode,
        seed=max(1, secrets.randbits(31)),
        players={1: player_one_id, 2: player_two_id},
        setups={1: {}, 2: {}},
        stage="planning" if mode == "rush" else "deck",
    )
    with db_connect() as db:
        accounts = [profile(db, uid) for uid in room.players.values()]
        if any(a["energy"] < 5 for a in accounts):
            await state.send_room(room, {"type": "error", "message": "Insufficient energy"})
            return
        for uid, account in zip(room.players.values(), accounts):
            account["energy"] -= 5
            save_profile(db, uid, account)
    state.rooms[match_id] = room
    state.user_room[player_one_id] = match_id
    state.user_room[player_two_id] = match_id

    payload_base = {
        "type": "match_found",
        "match_id": match_id,
        "mode": mode,
        "match_seed": room.seed,
        "players": {
            "1": {**(user_public(player_one_id) or {}), "setup": room.setups[1]},
            "2": {**(user_public(player_two_id) or {}), "setup": room.setups[2]},
        },
        "turn": room.turn,
    }
    for seat, uid in room.players.items():
        await state.send(uid, dict(payload_base, seat=seat, account=accounts[seat-1]))
    return room


async def leave_matchmaking(user_id: int) -> None:
    for mode in list(state.queues.keys()):
        state.queues[mode] = [e for e in state.queues[mode] if e.user_id != user_id]


async def handle_matchmaking_join(user_id: int, message: dict[str, Any]) -> None:
    mode = str(message.get("mode", "normal")).lower()
    if mode not in ("normal", "rush"):
        mode = "normal"
    setup = {}

    async with state.lock:
        await leave_matchmaking(user_id)
        if user_id in state.user_room:
            await state.send(user_id, {"type": "error", "message": "Already in a match."})
            return

        queue = state.queues.setdefault(mode, [])
        opponent: QueueEntry | None = None
        while queue:
            candidate = queue.pop(0)
            if candidate.user_id == user_id:
                continue
            if candidate.user_id not in state.connections:
                continue
            if candidate.user_id in state.user_room:
                continue
            opponent = candidate
            break

        if opponent is None:
            queue.append(QueueEntry(user_id=user_id, mode=mode, setup=setup))
            await state.send(user_id, {"type": "matchmaking_waiting", "mode": mode})
            return

        # Oldest waiting player receives seat 1 for deterministic ordering.
        await create_room(opponent.user_id, user_id, mode, opponent.setup, setup)


async def handle_friend_request(user_id: int, message: dict[str, Any]) -> None:
    code = str(message.get("friend_code", "")).strip().upper()
    with db_connect() as conn:
        other = conn.execute(
            "SELECT id FROM users WHERE friend_code = ?", (code,)
        ).fetchone()
        if not other:
            await state.send(user_id, {"type": "error", "message": "Friend code not found."})
            return
        other_id = int(other["id"])
        if other_id == user_id:
            await state.send(user_id, {"type": "error", "message": "You cannot add yourself."})
            return
        low, high = friend_pair(user_id, other_id)
        existing = conn.execute(
            "SELECT status FROM friendships WHERE user_low=? AND user_high=?",
            (low, high),
        ).fetchone()
        if existing and existing["status"] == "accepted":
            await state.send(user_id, {"type": "error", "message": "Already friends."})
            return
        conn.execute(
            """
            INSERT INTO friendships(user_low, user_high, status, requested_by, updated_at)
            VALUES(?, ?, 'pending', ?, ?)
            ON CONFLICT(user_low, user_high)
            DO UPDATE SET status='pending', requested_by=excluded.requested_by, updated_at=excluded.updated_at
            """,
            (low, high, user_id, time.time()),
        )
    await state.send_friend_lists(user_id, other_id)
    await state.send(other_id, {"type": "friend_request_received", "from": user_public(user_id)})


async def handle_friend_accept(user_id: int, message: dict[str, Any]) -> None:
    other_id = int(message.get("user_id", 0))
    low, high = friend_pair(user_id, other_id)
    with db_connect() as conn:
        row = conn.execute(
            "SELECT status, requested_by FROM friendships WHERE user_low=? AND user_high=?",
            (low, high),
        ).fetchone()
        if not row or row["status"] != "pending" or int(row["requested_by"]) == user_id:
            await state.send(user_id, {"type": "error", "message": "No incoming friend request."})
            return
        conn.execute(
            "UPDATE friendships SET status='accepted', updated_at=? WHERE user_low=? AND user_high=?",
            (time.time(), low, high),
        )
    await state.send_friend_lists(user_id, other_id)


def are_friends(a: int, b: int) -> bool:
    low, high = friend_pair(a, b)
    with db_connect() as conn:
        row = conn.execute(
            "SELECT status FROM friendships WHERE user_low=? AND user_high=?",
            (low, high),
        ).fetchone()
    return bool(row and row["status"] == "accepted")


async def handle_match_invite(user_id: int, message: dict[str, Any]) -> None:
    receiver_id = int(message.get("user_id", 0))
    if receiver_id == user_id or not are_friends(user_id, receiver_id):
        await state.send(user_id, {"type": "error", "message": "You can only invite friends."})
        return
    if receiver_id not in state.connections:
        await state.send(user_id, {"type": "error", "message": "Friend is offline."})
        return
    mode = str(message.get("mode", "normal")).lower()
    if mode not in ("normal", "rush"):
        mode = "normal"
    invite = Invite(
        invite_id=secrets.token_hex(6),
        sender_id=user_id,
        receiver_id=receiver_id,
        mode=mode,
        sender_setup={},
    )
    state.invites[invite.invite_id] = invite
    await state.send(
        receiver_id,
        {
            "type": "match_invite_received",
            "invite_id": invite.invite_id,
            "from": user_public(user_id),
            "mode": mode,
        },
    )
    await state.send(user_id, {"type": "match_invite_sent", "invite_id": invite.invite_id})


async def handle_match_invite_accept(user_id: int, message: dict[str, Any]) -> None:
    invite_id = str(message.get("invite_id", ""))
    invite = state.invites.get(invite_id)
    if not invite or invite.receiver_id != user_id:
        await state.send(user_id, {"type": "error", "message": "Invite is no longer valid."})
        return
    if time.time() - invite.created_at > INVITE_TTL_SECONDS:
        state.invites.pop(invite_id, None)
        await state.send(user_id, {"type": "error", "message": "Invite expired."})
        return
    if invite.sender_id not in state.connections:
        await state.send(user_id, {"type": "error", "message": "Inviter is offline."})
        return

    async with state.lock:
        await leave_matchmaking(invite.sender_id)
        await leave_matchmaking(user_id)
        if invite.sender_id in state.user_room or user_id in state.user_room:
            await state.send(user_id, {"type": "error", "message": "One player is already in a match."})
            return
        receiver_setup = {}
        await create_room(
            invite.sender_id,
            user_id,
            invite.mode,
            invite.sender_setup,
            receiver_setup,
        )
        state.invites.pop(invite_id, None)


async def handle_message(user_id: int, message: dict[str, Any]) -> None:
    msg_type = str(message.get("type", ""))
    if msg_type == "ping":
        await state.send(user_id, {"type": "pong", "time": time.time()})
    elif msg_type == "friend_list":
        await state.send(user_id, build_friend_list(user_id))
    elif msg_type == "friend_request":
        await handle_friend_request(user_id, message)
    elif msg_type == "friend_accept":
        await handle_friend_accept(user_id, message)
    elif msg_type == "matchmaking_join":
        await handle_matchmaking_join(user_id, message)
    elif msg_type == "matchmaking_cancel":
        await leave_matchmaking(user_id)
        await state.send(user_id, {"type": "matchmaking_cancelled"})
    elif msg_type == "match_invite":
        await handle_match_invite(user_id, message)
    elif msg_type == "match_invite_accept":
        await handle_match_invite_accept(user_id, message)


@dataclass
class Mailbox:
    session: str = field(default_factory=lambda: secrets.token_urlsafe(24))
    cursor: int = 0
    events: deque = field(default_factory=lambda: deque(maxlen=256))
    commands: deque = field(default_factory=lambda: deque(maxlen=512))


boxes: dict[int, Mailbox] = {}


@app.on_event("startup")
def startup():
    if os.getenv("DIVKUB_ENV", "production") not in ("test", "production"):
        raise RuntimeError("Invalid DIVKUB_ENV")
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    init_db()
    with db_connect() as db:
        db.executescript("""
            CREATE TABLE IF NOT EXISTS profiles_v7(uid INTEGER PRIMARY KEY, data TEXT NOT NULL);
            CREATE TABLE IF NOT EXISTS settlements_v7(mid TEXT PRIMARY KEY, digest TEXT NOT NULL);
        """)


def profile(db, uid):
    row = db.execute("SELECT data FROM profiles_v7 WHERE uid=?", (uid,)).fetchone()
    now = int(time.time())
    account = json.loads(row[0]) if row else dict(
        energy=20, energy_epoch=now, gold=0, wins=0, losses=0,
        champion_xp={name: 0 for name in CATALOG["skills"]})
    ticks = max(0, now - account["energy_epoch"]) // 720
    account["energy"] = min(20, account["energy"] + ticks)
    account["energy_epoch"] = now if account["energy"] == 20 else account["energy_epoch"] + ticks * 720
    return account


def save_profile(db, uid, account):
    db.execute("INSERT OR REPLACE INTO profiles_v7 VALUES (?,?)", (uid, json.dumps(account)))


def settle(room, winner, digest):
    accounts = {}
    with db_connect() as db:
        db.execute("INSERT INTO settlements_v7 VALUES (?,?)", (room.match_id, digest))
        db.execute("""INSERT INTO match_history
            (match_id, player_one_id, player_two_id, mode, winner_id, ended_at)
            VALUES (?,?,?,?,?,?)""", (room.match_id, *room.players.values(), room.mode,
                                     room.players.get(winner), time.time()))
        for seat, uid in room.players.items():
            account = profile(db, uid)
            if winner:
                amount = 30 if seat == winner else 10
                account["gold"] += amount
                account["wins" if seat == winner else "losses"] += 1
                if room.mode == "normal":
                    account["champion_xp"][room.setups[seat]["hero_kind"]] += amount
            save_profile(db, uid, account)
            accounts[uid] = account
    return accounts


def require(condition):
    if not condition:
        raise ValueError("Invalid command")


def validated_setup(uid, stage, data):
    if stage == "deck":
        entries = data["deck_entries"]
        require(isinstance(entries, list) and 1 <= len(entries) <= 18)
        clean = []
        totals = {}
        for e in entries:
            count = e["copies"]
            require(e["card_path"] in CATALOG["cards"] and type(count) is int and count > 0)
            path = e["card_path"]
            totals[path] = totals.get(path, 0) + count
            require(totals[path] <= CATALOG["cards"][path])
            clean.append(dict(card_path=e["card_path"], copies=count))
        require(sum(e["copies"] for e in clean) == 18)
        return dict(deck_entries=clean)
    hero, slot, skills = data["hero_kind"], data["hero_slot"], data["skills"]
    require(re.fullmatch("front_(left|middle_0|middle_1|right)", slot))
    catalog = CATALOG["skills"][hero]
    require(isinstance(skills, list) and len(skills) <= 4 and len(set(skills)) == len(skills))
    with db_connect() as db:
        xp = profile(db, uid)["champion_xp"][hero]
    level = 1
    while level < 20 and xp >= 100 + (level-1)*25:
        xp -= 100 + (level-1)*25
        level += 1
    if TEST:
        level = data.get("test_level", level)
        require(type(level) is int and 1 <= level <= 20)
    require(all(catalog[s][0] <= level for s in skills))
    require(sum(catalog[s][1] for s in skills) <= CATALOG["capacity"][level])
    return dict(hero_kind=hero, hero_slot=slot, skills=skills, level=level)


async def close_room(room, reason=None):
    if reason:
        await state.send_room(room, dict(type="state_desync", reason=reason,
                                         match_id=room.match_id, turn=room.turn))
    await state.send_room(room, dict(type="match_closed", match_id=room.match_id))
    state.rooms.pop(room.match_id, None)
    for uid in room.players.values():
        state.user_room.pop(uid, None)


async def play(room, uid, msg):
    seat = room.seat_for(uid)
    other = room.players[room.other_seat(seat)]
    kind = msg["type"]
    base = dict(turn=room.turn, match_id=room.match_id)
    if kind in ("match_leave", "client_fault"):
        return await close_room(room, "opponent_left" if kind == "match_leave" else "client_fault")
    if kind == "match_setup":
        stage = room.stage
        require(stage in ("deck", "hero") and msg["stage"] == stage and seat not in room.confirmed)
        room.setups[seat].update(validated_setup(uid, stage, msg["setup"]))
        room.confirmed.add(seat)
        if len(room.confirmed) < 2:
            return await state.send(uid, dict(base, type="match_setup_waiting", stage=stage))
        room.confirmed.clear()
        room.stage = "hero" if stage == "deck" else "planning"
        players = {str(s): dict(user_public(u), setup=room.setups[s].copy()) for s,u in room.players.items()}
        return await state.send_room(room, dict(base, type="match_setup_ready", stage=stage,
                                                players=players, match_seed=room.seed))
    require(msg["turn"] == room.turn)
    if kind == "turn_complete":
        over, winner, digest = msg["game_over"], msg["winner_seat"], msg["state_digest"]
        require(type(over) is bool and type(winner) is int and winner in (0,1,2))
        require(over or not winner)
        require(room.stage == "combat" or (room.stage == "planning" and room.special_pending and over))
        require(re.fullmatch("[0-9a-f]{64}", digest) and seat not in room.reports)
        room.reports[seat] = (over, winner, digest)
        if len(room.reports) < 2:
            return
        if room.reports[1] != room.reports[2]:
            return await close_room(room, "state_digest_mismatch")
        if over:
            for player, account in settle(room, winner, digest).items():
                await state.send(player, dict(base, type="game_over_commit", winner_seat=winner, account=account))
            return await close_room(room)
        room.turn += 1
        room.stage = "planning"
        room.special_pending = False
        room.reports.clear()
        room.used.clear()
        room.ready_meta.clear()
        room.hidden_actions = {1: [], 2: []}
        return await state.send_room(room, dict(base, type="turn_start", turn=room.turn))
    if kind == "reveal_ready":
        require(room.stage == "reveal")
        room.confirmed.add(seat)
        if len(room.confirmed) == 2:
            room.stage = "combat"
            room.confirmed.clear()
            await state.send_room(room, dict(base, type="combat_start", battle_seed=secrets.randbits(30)+1,
                                             next_turn_seed=secrets.randbits(30)+1))
        return
    require(room.stage == "planning" and seat not in room.ready_meta and not room.reports)
    if kind == "turn_ready":
        keep = msg["keep_ids"]
        require(isinstance(keep, list) and len(keep) <= 18 and all(type(i) is int for i in keep))
        room.ready_meta[seat] = dict(keep_ids=keep)
        await state.send(uid, dict(base, type="turn_ready_accepted"))
        await state.send(other, dict(base, type="opponent_ready"))
        if len(room.ready_meta) == 2:
            room.stage = "reveal"
            await state.send_room(room, dict(base, type="turn_reveal", meta=room.ready_meta.copy(),
                                             actions=room.hidden_actions))
        return
    action = msg["action"]
    name = action["kind"]
    if kind == "public_action":
        if name == "meta_skill":
            setup = room.setups[seat]
            skill = action["skill_id"]
            require(skill in setup["skills"] and CATALOG["skills"][setup["hero_kind"]][skill][2])
            require((seat,skill) not in room.used)
            room.used.add((seat,skill))
            action = dict(kind=name, skill_id=skill)
        else:
            require(name == "special_attack" and room.mode == "normal")
            room.special_pending = True
            action = dict(kind=name)
        return await state.send_room(room, dict(base, type=kind, sender_seat=seat, action=action,
                                                rng_seed=secrets.randbits(30)+1))
    require(kind == "hidden_action" and name in ("play","move","hero_active","rush_transform"))
    require(name != "rush_transform" or room.mode == "rush")
    index = len(room.hidden_actions[seat])+1
    seed = (room.seed*1103515245 + room.turn*12345 + seat*2654435761 + index*1013904223) & 0x7fffffff
    require(index <= 128 and action["_client_action_index"] == index and action["_rng_seed"] == max(1,seed))
    fields = {"play": ["card_id","slot"], "move": ["card_id","from_slot","to_slot"],
              "hero_active": [], "rush_transform": ["target_id","gesture"]}[name]
    require(name != "hero_active" or room.mode == "normal")
    for field_name in fields:
        value = action[field_name]
        require(type(value) is int and 0 <= value <= 2**53-1)
        if field_name.endswith("slot"):
            require(value < 8)
        if field_name == "gesture":
            require(value <= 2)
    action = {key: action[key] for key in ["kind","_client_action_index","_rng_seed",*fields]}
    room.hidden_actions[seat].append(action)
    await state.send(uid, dict(base, type="hidden_action_accepted", action=action))
    await state.send(other, dict(base, type="hidden_state_action", action=action, sender_seat=seat))


async def drop(uid):
    await leave_matchmaking(uid)
    if uid in state.user_room:
        await close_room(state.rooms[state.user_room[uid]], "opponent_disconnected")
    state.connections.pop(uid, None)
    boxes.pop(uid, None)


async def sweep():
    now = time.time()
    for uid, seen in list(state.connections.items()):
        if seen < now - MATCH_RECONNECT_SECONDS:
            await drop(uid)
    for key, invite in list(state.invites.items()):
        if now - invite.created_at > INVITE_TTL_SECONDS:
            state.invites.pop(key)


def authenticate(token, session):
    with db_connect() as db:
        row = db.execute("SELECT id FROM users WHERE token=?", (token,)).fetchone()
    if not row or row[0] not in boxes or boxes[row[0]].session != session:
        raise HTTPException(401)
    state.connections[row[0]] = time.time()
    return row[0]


@app.get("/health")
async def health():
    return dict(ok=True, test=TEST, protocol_version=PROTOCOL)


@app.post("/api/connect")
async def connect(body: dict):
    if body.get("protocol_version") != PROTOCOL or body.get("test") is not TEST:
        return dict(ok=False, message="Server environment or protocol mismatch")
    await sweep()
    token = body.get("token")
    if token:
        with db_connect() as db:
            if not isinstance(token,str) or not db.execute("SELECT id FROM users WHERE token=?", (token,)).fetchone():
                return dict(ok=False, message="Unknown account token")
    user = get_or_create_user(token, body.get("username"))
    uid = user["id"]
    if token and body.get("username"):
        with db_connect() as db:
            db.execute("UPDATE users SET username=? WHERE id=?", (clean_username(body["username"]), uid))
    await drop(uid)
    state.connections[uid] = time.time()
    boxes[uid] = Mailbox()
    with db_connect() as db:
        account = profile(db, uid)
    return dict(ok=True, token=user["token"], session=boxes[uid].session, user=user_public(uid), account=account,
                server_epoch=EPOCH, event_cursor=0, events=[], protocol_version=PROTOCOL, test=TEST)


@app.get("/api/events")
async def events(after: int = 0, x_rps_token: str = Header(""), x_rps_session: str = Header("")):
    await sweep()
    uid = authenticate(x_rps_token, x_rps_session)
    box = boxes[uid]
    if after > box.cursor or (box.events and after < box.events[0]["_http_event_id"]-1):
        await drop(uid)
        raise HTTPException(409)
    return dict(ok=True, server_epoch=EPOCH, match_active=uid in state.user_room,
                events=[e for e in box.events if e["_http_event_id"] > after])


@app.post("/api/disconnect")
async def disconnect(x_rps_token: str = Header(""), x_rps_session: str = Header("")):
    await drop(authenticate(x_rps_token, x_rps_session))
    return dict(ok=True)


@app.post("/api/message")
async def message(body: dict, x_rps_token: str = Header(""), x_rps_session: str = Header("")):
    await sweep()
    uid = authenticate(x_rps_token, x_rps_session)
    box = boxes[uid]
    key = body.get("client_command_id")
    room = state.rooms.get(state.user_room.get(uid))
    try:
        require(isinstance(key,str) and 0 < len(key) <= 128)
        if key in box.commands:
            return dict(ok=True)
        if body.get("type") == "matchmaking_join" and body.get("protocol_version") != PROTOCOL:
            raise ValueError("version")
        if body.get("match_id"):
            if room and body["match_id"] == room.match_id:
                await play(room, uid, body)
        else:
            await handle_message(uid, body)
        box.commands.append(key)
    except (ValueError, KeyError, TypeError, IndexError, AttributeError, OverflowError):
        if room:
            await close_room(room, "invalid_" + str(body.get("type"))[:40])
        else:
            await state.send(uid, dict(type="error", message="Invalid request"))
    return dict(ok=True)
