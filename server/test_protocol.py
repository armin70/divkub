"""Run from server/ with python -m unittest test_protocol. Only temporary DBs."""
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from fastapi.testclient import TestClient
import main


class ProtocolTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        env = patch.multiple(main, TEST=False, DB_PATH=Path(tmp.name)/"test.db",
                             state=main.OnlineState(), boxes={})
        env.start()
        self.addCleanup(env.stop)
        self.client = TestClient(main.app)
        self.client.__enter__()
        self.addCleanup(self.client.__exit__, None, None, None)
        self.seq = 0
        self.players = [self.login(), self.login()]
        self.mid = ""

    def login(self, **args):
        return self.client.post("/api/connect", json=dict(
            {"protocol_version":7, "test":False, "username":"Tester"}, **args)).json()

    def headers(self, i):
        p = self.players[i]
        return {"X-RPS-Token":p["token"], "X-RPS-Session":p["session"]}

    def events(self, i=0):
        return self.client.get("/api/events", headers=self.headers(i)).json()["events"]

    def send(self, i, name, **args):
        self.seq += 1
        data = dict(type=name, match_id=self.mid, client_command_id=str(self.seq), **args)
        for _ in range(2):  # resend each command, including the final settlement
            self.assertTrue(self.client.post("/api/message", headers=self.headers(i), json=data).json()["ok"])

    def pair(self, mode="normal"):
        for i in range(2):
            self.send(i,"matchmaking_join",mode=mode,protocol_version=7)
        event = self.events()[-1]
        self.assertEqual(event["account"]["energy"],15)
        self.mid = event["match_id"]
        if mode == "normal":
            deck = [dict(card_path=k, copies=2) for k in list(main.CATALOG["cards"])[:9]]
            for i in range(2):
                self.send(i,"match_setup",stage="deck",setup=dict(deck_entries=deck))

    def hero(self, i, *skills):
        self.send(i,"match_setup",stage="hero",setup=dict(
            hero_kind="rostam",hero_slot="front_left",skills=list(skills),test_level=20))

    def finish(self, mismatch=False, winner=1):
        for kind in ("turn_ready", "reveal_ready"):
            for i in range(2):
                self.send(i, kind, turn=1, keep_ids=[])
        for i in range(2):
            self.send(i, "turn_complete", turn=1, game_over=True, winner_seat=winner,
                      state_digest=("b" if mismatch and i else "a")*64)

    def test_isolation(self):
        for args in [dict(test=True),dict(protocol_version=6),dict(token="unknown")]:
            self.assertFalse(self.login(**args)["ok"])
        self.login(token=self.players[0]["token"])
        self.assertEqual(self.client.get("/api/events",headers=self.headers(0)).status_code,401)

    def test_production_ignores_debug_level(self):
        self.pair()
        self.hero(0,"seven_khans")
        self.assertEqual(self.events()[-2]["type"],"state_desync")

    def test_loadout(self):
        with patch.object(main, "TEST", True):
            for ids in [["naaz_sleep"]*2,["hunger"],["naaz_sleep","rakhsh_active","rakhsh_passive"]]:
                with self.assertRaises((ValueError, KeyError)):
                    main.validated_setup(1,"hero",dict(hero_kind="rostam",hero_slot="front_left",
                                                        skills=ids,test_level=20))

    def test_skill_replay(self):
        with main.db_connect() as db:
            a = main.profile(db,1)
            a["champion_xp"]["rostam"] = 750
            main.save_profile(db,1,a)
        self.pair()
        self.hero(0,"naaz_sleep")
        self.hero(1)
        action = dict(kind="meta_skill",skill_id="naaz_sleep")
        self.send(0,"public_action",turn=1,action=action)
        self.assertEqual(self.events(1)[-1]["action"], action)
        self.send(0,"public_action",turn=1,action=action)
        self.assertEqual(self.events()[-2]["type"],"state_desync")

    def test_settlement(self):
        self.pair()
        self.hero(0)
        self.hero(1)
        self.finish()
        for i, amount in enumerate((30,10)):
            self.assertEqual(self.events(i)[-2]["type"],"game_over_commit")
            account = self.login(token=self.players[i]["token"])["account"]
            self.assertEqual(account["gold"],amount)
            self.assertEqual(account["champion_xp"]["rostam"],amount)

    def test_mismatch(self):
        self.pair("rush")
        self.finish(mismatch=True)
        self.assertEqual(self.events()[-2]["reason"],"state_digest_mismatch")
        self.assertEqual(self.login(token=self.players[0]["token"])["account"]["gold"],0)

    def test_rush(self):
        self.pair("rush")
        self.finish()
        account = self.events()[-2]["account"]
        self.assertEqual(account["gold"],30)
        self.assertFalse(any(account["champion_xp"].values()))

    def test_draw(self):
        self.pair("rush")
        self.finish(winner=0)
        self.assertEqual(self.events()[-2]["account"]["gold"],0)

    def test_hidden_and_leave(self):
        self.pair()
        self.hero(0)
        self.hero(1)
        seed = self.events()[-1]["match_seed"]
        rng = max(1, (seed*1103515245 + 12345 + 2654435761 + 1013904223) & 0x7fffffff)
        action = dict(kind="hero_active", _client_action_index=1, _rng_seed=rng)
        self.send(0, "hidden_action", turn=1, action=action)
        self.assertEqual(self.events()[-1]["type"], "hidden_action_accepted")
        self.assertEqual(self.events(1)[-1]["type"], "hidden_state_action")
        self.send(0,"match_leave")
        self.assertEqual(self.events(1)[-1]["type"],"match_closed")
        self.assertFalse(main.state.rooms)
