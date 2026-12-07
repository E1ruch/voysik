#!/usr/bin/env python3
"""Verify text messages, paging and private channel access on the local stack."""

from concurrent.futures import ThreadPoolExecutor
from urllib.parse import urlencode
from uuid import uuid4

from community_smoke import ACCEPT_INVITE, COMMUNITIES, expect, new_player, sign_out
from profile_smoke import API, request_json


def verify_messages(owner, member, outsider):
    community = expect(201, request_json(COMMUNITIES, "POST", owner, {"name": "Тест чата"}))
    channels_url = f"{COMMUNITIES}/{community['id']}/channels"
    text = expect(201, request_json(channels_url, "POST", owner, {"name": "Общий", "type": "text"}))
    voice = expect(201, request_json(channels_url, "POST", owner, {"name": "Голос", "type": "voice"}))
    invite = expect(201, request_json(f"{COMMUNITIES}/{community['id']}/invites", "POST", owner, {}))
    expect(200, request_json(ACCEPT_INVITE, "POST", member, {"code": invite["code"]}))

    messages = f"{API}/v1/channels/{text['id']}/messages"
    voice_messages = f"{API}/v1/channels/{voice['id']}/messages"
    assert expect(200, request_json(messages, token=member)) == {"messages": [], "nextBefore": ""}
    first = {"clientMessageId": str(uuid4()), "text": "Готовы к игре?"}
    for token, url, status in ((None, messages, 401), (outsider, messages, 404), (member, voice_messages, 404)):
        expect(status, request_json(url, token=token))
        expect(status, request_json(url, "POST", token, first))

    with ThreadPoolExecutor(max_workers=2) as pool:
        requests = [pool.submit(request_json, messages, "POST", owner, first) for _ in range(2)]
        results = [request.result() for request in requests]
    assert sorted(status for status, _ in results) == [200, 201], results
    original, duplicate = (body for _, body in results)
    assert original == duplicate and original["text"] == first["text"]
    owner_profile = expect(200, request_json(f"{API}/v1/me", token=owner))
    assert (original["authorId"], original["authorName"]) == (owner_profile["id"], owner_profile["displayName"])

    member_profile = expect(200, request_json(f"{API}/v1/me", token=member))
    reply = expect(201, request_json(messages, "POST", member,
                                    {"clientMessageId": str(uuid4()), "text": "Да, захожу!"}))
    assert (reply["authorId"], reply["authorName"]) == (member_profile["id"], member_profile["displayName"])

    latest = expect(200, request_json(messages + "?limit=1", token=owner))
    assert latest["messages"] == [reply] and latest["nextBefore"]
    older_url = messages + "?" + urlencode({"before": latest["nextBefore"], "limit": 1})
    assert expect(200, request_json(older_url, token=owner)) == {"messages": [original], "nextBefore": ""}
    for token in (owner, member):
        assert expect(200, request_json(messages, token=token)) == {
            "messages": [original, reply], "nextBefore": "",
        }


def verify():
    players = []
    try:
        for _ in range(3):
            _, tokens = new_player()
            players.append(tokens)
        verify_messages(*(tokens["accessToken"] for tokens in players))
    finally:
        for tokens in players:
            sign_out(tokens)
    print("Chat history, concurrent duplicate sends, paging and private access verified.")


if __name__ == "__main__":
    verify()
