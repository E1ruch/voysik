#!/usr/bin/env python3
"""Verify community membership and access on the local stack."""

from base64 import urlsafe_b64decode
from concurrent.futures import ThreadPoolExecutor
import json
import secrets
import time

from profile_smoke import API, account, request_json


COMMUNITIES = API + "/v1/communities"
ACCEPT_INVITE = API + "/v1/invites/accept"


def expect(status, result):
    actual, body = result
    assert actual == status, f"Expected HTTP {status}, got {actual}"
    return body


def new_player():
    credentials = {
        "email": f"community-{secrets.token_hex(8)}@example.test",
        "password": secrets.token_urlsafe(24),
    }
    return credentials, expect(200, account("register", credentials))


def sign_out(tokens):
    expect(204, account("sign-out", {"refreshToken": tokens["refreshToken"]}))


def join_voice(channel, token=None):
    return request_json(f"{API}/v1/channels/{channel['id']}/voice/join", "POST", token)


def verify_channels(created, owner, other, outsider):
    community_url = f"{COMMUNITIES}/{created['id']}"
    channels, invites = community_url + "/channels", community_url + "/invites"
    assert expect(200, request_json(channels, token=owner)) == []
    expect(400, request_json(channels, "POST", owner, {"name": "Канал", "type": "video"}))
    text = expect(201, request_json(channels, "POST", owner, {"name": "Общий", "type": "text"}))
    voice = expect(201, request_json(channels, "POST", owner, {"name": "Разговор", "type": "voice"}))
    voice_url = f"{channels}/{voice['id']}"
    renamed = expect(200, request_json(voice_url, "PATCH", owner, {"name": " Комната "}))
    assert renamed == {**voice, "name": "Комната"}
    expect(400, request_json(voice_url, "PATCH", owner, {"name": "Канал", "type": "text"}))
    expect(401, join_voice(voice))
    expect(404, join_voice(voice, other))
    expect(404, request_json(channels, token=other))
    expect(404, request_json(channels, "POST", other, {"name": "Канал", "type": "text"}))

    revoked = expect(201, request_json(invites, "POST", owner, {}))
    assert revoked["maxUses"] == 1
    revoke_url = f"{invites}/{revoked['id']}"
    expect(404, request_json(revoke_url, "DELETE", other))
    expect(204, request_json(revoke_url, "DELETE", owner))
    expect(204, request_json(revoke_url, "DELETE", owner))
    expect(403, request_json(ACCEPT_INVITE, "POST", other, {"code": revoked["code"]}))
    expect(400, request_json(invites, "POST", owner, {"maxUses": 0}))
    expired = expect(201, request_json(invites, "POST", owner, {"expiresIn": 1}))
    time.sleep(1.1)
    expect(403, request_json(ACCEPT_INVITE, "POST", other, {"code": expired["code"]}))
    assert expect(200, request_json(COMMUNITIES, token=other)) == []

    active = expect(201, request_json(invites, "POST", owner, {"expiresIn": 60, "maxUses": 1}))
    code = {"code": active["code"]}
    expect(401, request_json(ACCEPT_INVITE, "POST", body=code))
    expect(403, request_json(ACCEPT_INVITE, "POST", other, {"code": "unknown"}))
    with ThreadPoolExecutor(max_workers=2) as pool:
        futures = {token: pool.submit(request_json, ACCEPT_INVITE, "POST", token, code)
                   for token in (other, outsider)}
        results = {token: future.result() for token, future in futures.items()}
    assert sorted(status for status, _ in results.values()) == [200, 403]
    member, joined = next((token, body) for token, (status, body) in results.items() if status == 200)
    excluded = next(token for token, (status, _) in results.items() if status == 403)
    assert joined == {**created, "role": "member"}
    assert expect(200, request_json(ACCEPT_INVITE, "POST", member, code)) == joined
    assert expect(200, request_json(ACCEPT_INVITE, "POST", owner, code)) == created
    assert expect(200, request_json(COMMUNITIES, token=member)) == [joined]
    assert expect(200, request_json(COMMUNITIES, token=excluded)) == []
    assert expect(200, request_json(channels, token=member)) == [text, renamed]
    expect(403, request_json(channels, "POST", member, {"name": "Канал", "type": "text"}))
    expect(403, request_json(voice_url, "PATCH", member, {"name": "Канал"}))
    expect(403, request_json(voice_url, "DELETE", member))
    expect(403, request_json(invites, "POST", member, {}))
    expect(403, request_json(f"{invites}/{active['id']}", "DELETE", member))
    expect(404, request_json(channels, token=excluded))
    expect(404, join_voice(voice, excluded))
    expect(404, join_voice(text, member))

    for token in (owner, member):
        response = expect(200, join_voice(voice, token))
        assert response["room"] == {"id": voice["id"], "name": "Комната"}
        profile = expect(200, request_json(API + "/v1/me", token=token))
        payload = response["accessToken"].split(".")[1]
        claims = json.loads(urlsafe_b64decode(payload + "=" * (-len(payload) % 4)))
        assert claims["sub"] == profile["id"] and claims["name"] == profile["displayName"]
        assert claims["exp"] - claims["iat"] == 300
        assert claims["video"] == {
            "room": voice["id"], "roomJoin": True, "canPublish": True, "canSubscribe": True,
            "canPublishSources": ["microphone"], "canPublishData": False,
        }

    unrelated = expect(201, request_json(COMMUNITIES, "POST", excluded, {"name": "Другая команда"}))
    other_channels = f"{COMMUNITIES}/{unrelated['id']}/channels"
    expect(404, request_json(f"{other_channels}/{voice['id']}", "DELETE", excluded))
    expect(404, request_json(f"{COMMUNITIES}/{unrelated['id']}/invites/{active['id']}", "DELETE", excluded))
    expect(204, request_json(voice_url, "DELETE", owner))
    expect(404, join_voice(voice, member))
    assert expect(200, request_json(channels, token=member)) == [text]


def verify():
    expect(401, request_json(COMMUNITIES))
    expect(401, request_json(COMMUNITIES, "POST", body={"name": "Тест"}))
    owner_credentials, owner = new_player()
    players = []
    try:
        _, other = new_player()
        players.append(other)
        _, outsider = new_player()
        players.append(outsider)
        access = owner["accessToken"]
        expect(401, request_json(COMMUNITIES, token=owner["refreshToken"]))
        for invalid in ({"name": " "}, {"name": "a\x00b"}, {"name": "я" * 41}, {"name": "Тест", "role": "admin"}):
            expect(400, request_json(COMMUNITIES, "POST", access, invalid))
        assert expect(200, request_json(COMMUNITIES, token=access)) == []
        created = expect(201, request_json(COMMUNITIES, "POST", access, {"name": "  Команда  "}))
        assert created["name"] == "Команда" and created["role"] == "owner" and created["id"]
        sign_out(owner)
        expect(401, request_json(COMMUNITIES, token=access))
        owner = expect(200, account("sign-in", owner_credentials))
        assert expect(200, request_json(COMMUNITIES, token=owner["accessToken"])) == [created]
        assert expect(200, request_json(COMMUNITIES, token=other["accessToken"])) == []
        verify_channels(created, owner["accessToken"], other["accessToken"], outsider["accessToken"])
    finally:
        sign_out(owner)
        for player in players:
            sign_out(player)
    print("Community creation, private channels, invite limits and account voice grants verified.")


if __name__ == "__main__":
    verify()
