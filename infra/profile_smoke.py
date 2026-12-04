#!/usr/bin/env python3
"""Verify password sign-in, session rotation and profile storage on the local stack."""

import json
import secrets
from urllib.error import HTTPError
from urllib.request import Request, urlopen


API = "http://127.0.0.1:8080"
EMAIL = "player@example.test"
PASSWORD = "voysik-local-password"


def request_json(url, method="GET", token=None, body=None):
    headers = {"Accept": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    if body is not None:
        headers["Content-Type"] = "application/json"
    data = json.dumps(body).encode() if body is not None else None
    request = Request(url, method=method, headers=headers, data=data)
    try:
        with urlopen(request, timeout=10) as response:
            return response.status, json.load(response) if response.status != 204 else None
    except HTTPError as error:
        with error:
            return error.code, json.load(error)


def account(action, body):
    return request_json(API + "/v1/account/" + action, "POST", body=body)


def verify():
    url = API + "/v1/me"
    assert request_json(url)[0] == 401, "Anonymous profile access"
    assert account("sign-in", {"email": EMAIL, "password": "incorrect"})[0] == 401
    status, tokens = account("sign-in", {"email": EMAIL, "password": PASSWORD})
    assert status == 200 and tokens["accessToken"] != tokens["refreshToken"]
    access = tokens["accessToken"]
    assert request_json(url, token=tokens["refreshToken"])[0] == 401
    status, original = request_json(url, token=access)
    assert status == 200 and original["email"] == EMAIL
    edited = {"displayName": "Игрок Voysik", "handle": "smoke_" + secrets.token_hex(4),
              "bio": "Проверка сохранения", "version": original["version"]}
    status, current = request_json(url, "PATCH", access, edited)
    assert status == 200 and current["version"] == original["version"] + 1
    active = tokens
    try:
        status, conflict = request_json(url, "PATCH", access, edited)
        assert status == 409 and conflict["error"] == "profile_conflict", "Stale edit was accepted"
        refresh = {"refreshToken": tokens["refreshToken"]}
        status, rotated = account("refresh", refresh)
        assert status == 200
        active = rotated
        assert account("refresh", refresh)[0] == 401, "Used refresh token was accepted"
        assert request_json(url, token=access)[0] == 401, "Rotated access token was accepted"
        status, reloaded = request_json(url, token=active["accessToken"])
        assert status == 200 and reloaded == current and reloaded["id"] == original["id"]
    finally:
        restore = {key: original[key] for key in ("displayName", "handle", "bio")}
        restore["version"] = current["version"]
        assert request_json(url, "PATCH", active["accessToken"], restore)[0] == 200
        assert account("sign-out", {"refreshToken": active["refreshToken"]})[0] == 204
    assert request_json(url, token=active["accessToken"])[0] == 401
    assert account("refresh", {"refreshToken": active["refreshToken"]})[0] == 401
    print("Password sign-in, profile, session rotation and sign-out verified.")


if __name__ == "__main__":
    verify()
