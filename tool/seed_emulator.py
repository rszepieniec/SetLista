"""Wypełnia LOKALNY emulator Firebase przykładowymi danymi do testów ręcznych.

Uruchom emulator:   firebase emulators:start --only auth,firestore --project setlista-app
Potem:              python3 tool/seed_emulator.py
Aplikacja:          flutter run --dart-define=USE_EMULATOR=true

Działa tylko na emulatorze (localhost) - prawdziwego projektu nie dotyka.
Konta testowe (tylko w emulatorze):
"""

import json
import urllib.request
from datetime import datetime, timedelta, timezone

PROJECT = "setlista-app"
AUTH = "http://127.0.0.1:9099"
FIRESTORE = f"http://127.0.0.1:8080/v1/projects/{PROJECT}/databases/(default)/documents"

# Hasło wyłącznie do kont w lokalnym emulatorze.
TEST_PASSWORD = "setlista-test-123"
USERS = [
    ("tester@example.test", "Tester"),
    ("adam@example.test", "Adam Kowalski"),
]


def request(method, url, body=None, headers=None):
    req = urllib.request.Request(
        url,
        data=json.dumps(body).encode() if body is not None else None,
        headers={"Content-Type": "application/json", **(headers or {})},
        method=method,
    )
    with urllib.request.urlopen(req) as response:
        text = response.read().decode()
        return json.loads(text) if text else {}


def firestore(method, path, fields):
    # "Bearer owner" - emulator pomija reguły bezpieczeństwa.
    return request(
        method,
        f"{FIRESTORE}/{path}",
        {"fields": fields},
        {"Authorization": "Bearer owner"},
    )


def s(value):
    return {"stringValue": value}


def ts(dt):
    return {"timestampValue": dt.strftime("%Y-%m-%dT%H:%M:%SZ")}


def string_map(d):
    return {"mapValue": {"fields": {k: s(v) for k, v in d.items()}}}


def array(values):
    return {"arrayValue": {"values": [s(v) for v in values]}}


def create_user(email, name):
    signup = f"{AUTH}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=emulator"
    try:
        user = request("POST", signup, {"email": email, "password": TEST_PASSWORD, "returnSecureToken": True})
    except urllib.error.HTTPError:
        signin = f"{AUTH}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=emulator"
        user = request("POST", signin, {"email": email, "password": TEST_PASSWORD, "returnSecureToken": True})
    update = f"{AUTH}/identitytoolkit.googleapis.com/v1/accounts:update?key=emulator"
    request("POST", update, {"idToken": user["idToken"], "displayName": name})
    return user["localId"]


def main():
    now = datetime.now(timezone.utc)
    uids = {name: create_user(email, name) for email, name in USERS}
    tester, adam = uids["Tester"], uids["Adam Kowalski"]

    for name, uid in uids.items():
        firestore("PATCH", f"users/{uid}", {"displayName": s(name), "email": s(f"{name}@example.test")})
        firestore("PATCH", f"teams/personal_{uid}", {
            "name": s("Mój śpiewnik"), "ownerId": s(uid), "personal": {"booleanValue": True},
            "roles": string_map({uid: "owner"}), "memberIds": array([uid]),
            "memberNames": string_map({uid: name}), "createdAt": ts(now),
        })

    team = "zespol-testowy"
    firestore("PATCH", f"teams/{team}", {
        "name": s("Zespół testowy"), "ownerId": s(tester), "personal": {"booleanValue": False},
        "roles": string_map({tester: "owner", adam: "editor"}), "memberIds": array([tester, adam]),
        "memberNames": string_map({tester: "Tester", adam: "Adam Kowalski"}), "createdAt": ts(now),
    })

    songs = {
        "barka": ("Barka", "Pan kiedyś stanął nad brzegiem"),
        "cicha-noc": ("Cicha noc", "Cicha noc, święta noc"),
        "abba": ("Abba Ojcze", "Ty wyzwoliłeś nas Panie"),
        "hallelujah": ("Hallelujah", "I heard there was a secret chord"),
    }
    for song_id, (title, lyrics) in songs.items():
        firestore("PATCH", f"teams/{team}/songs/{song_id}", {
            "title": s(title), "author": s(""), "lyrics": s(lyrics),
            "updatedAt": ts(now), "updatedBy": s(adam),
        })
    for song_id in ("barka", "abba"):
        title, lyrics = songs[song_id]
        firestore("PATCH", f"teams/personal_{tester}/songs/{song_id}", {
            "title": s(title), "author": s(""), "lyrics": s(lyrics),
            "updatedAt": ts(now), "updatedBy": s(tester),
        })

    # Setlista utworzona przez Adama - Tester (właściciel) może ją edytować.
    firestore("PATCH", f"teams/{team}/playlists/proba", {
        "name": s("Próba w czwartek"), "date": {"nullValue": None},
        "songIds": array(list(songs)), "createdBy": s(adam),
        "createdAt": ts(now - timedelta(hours=1)), "updatedAt": ts(now - timedelta(hours=1)),
    })
    firestore("PATCH", f"teams/{team}/messages/proba", {
        "type": s("setlist"), "text": s("udostępnił(a) setlistę „Próba w czwartek”"),
        "subject": s("Próba w czwartek"), "count": {"integerValue": str(len(songs))},
        "playlistId": s("proba"), "authorId": s(adam), "authorName": s("Adam Kowalski"),
        "authorForm": s("n"), "createdAt": ts(now - timedelta(hours=1)),
    })
    print("Gotowe: 2 konta testowe, zespół, 4 piosenki, setlista „Próba w czwartek”.")


if __name__ == "__main__":
    main()
