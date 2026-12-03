"""A stand-in for the parts of Online Scout Manager that the audit uses. All people here are invented."""
import base64
import hashlib
import html
import json
import secrets
from datetime import date, timedelta
from http.server import BaseHTTPRequestHandler
from urllib.parse import parse_qs, urlencode, urlsplit

ORIGIN = "https://localhost:4443"
CLIENT_ID = "e2e-client"
REDIRECT_URI = "http://localhost:3100"

TERM = {
    "term_id": 501,
    "name": "Current Term",
    "startdate": str(date.today() - timedelta(days=30)),
    "enddate": str(date.today() + timedelta(days=30)),
}


def section(section_id, name, kind):
    return {"section_id": section_id, "section_name": name, "section_type": kind, "group_id": 9,
            "group_name": "1st Testville", "upgrades": {}, "terms": [TERM]}


PROFILE = {
    "user_id": 3, "full_name": "Test Leader", "email": "leader@example.com", "profile_picture_url": "",
    "scopes": ["section:member:read"], "has_parent_access": False, "has_section_access": True,
    "sections": [section(101, "Test Beavers", "beavers"), section(102, "Test Cubs", "cubs")],
}

# Who can log in, by the name on the login page.
USERS = {
    "Test Leader": PROFILE,
    "Single Section Leader": PROFILE | {"user_id": 4, "full_name": "Single Section Leader",
                                        "sections": [section(102, "Test Cubs", "cubs")]},
}


def member(member_id, first_name, patrol_id, custom_data):
    return {"member_id": member_id, "first_name": first_name, "last_name": "Fictional", "age": "9 / 2",
            "age_years": 9, "age_months": 2, "date_of_birth": "2017-01-01", "section_id": 102,
            "patrol_id": patrol_id, "active": True, "custom_data": custom_data}


# custom_data is {group: {field: value}}. Field 11 is the postcode; group 6 is the member, 1 and 2 are contacts
# and 4 is the doctor, whose postcode must be ignored.
MEMBERS = {
    "11": member(11, "Ann", 1, {"1": {"11": "SG6 3AA"}, "4": {"11": "SG6 9ZZ"}, "6": {"11": "SG6 1AA"}}),
    "12": member(12, "Bob", 1, {"6": {"7": "1 High Street", "11": "sg188ab"}}),
    "13": member(13, "Cat", 2, {"6": {"11": "SG7 5AA"}}),
    "14": member(14, "Adult", -2, {"6": {"11": "SG6 2BB"}}),
}

codes = {}  # code: (PKCE challenge, user name)
tokens = {}  # access token: user name


class FakeOsm(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, status, body, content_type="application/json", headers=()):
        payload = (body if isinstance(body, str) else json.dumps(body)).encode()
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(payload)))
        for name, value in headers:
            self.send_header(name, value)
        self.end_headers()
        self.wfile.write(payload)

    def user(self):
        return tokens.get(self.headers.get("Authorization", "").removeprefix("Bearer "))

    def do_GET(self):
        url = urlsplit(self.path)
        query = {key: values[0] for key, values in parse_qs(url.query).items()}

        if url.path == "/.well-known/openid-configuration":
            return self.reply(200, {
                "issuer": ORIGIN,
                "authorization_endpoint": f"{ORIGIN}/oauth/openid/authorize",
                "token_endpoint": f"{ORIGIN}/oauth/openid/token",
                "jwks_uri": f"{ORIGIN}/oauth/openid/keys",
                "response_types_supported": ["code"],
                "grant_types_supported": ["authorization_code"],
                "code_challenge_methods_supported": ["S256"],
                "token_endpoint_auth_methods_supported": ["none"],
            })

        if url.path == "/oauth/openid/authorize":
            if (query.get("client_id"), query.get("redirect_uri"), query.get("response_type"),
                    query.get("code_challenge_method")) != (CLIENT_ID, REDIRECT_URI, "code", "S256") \
                    or not query.get("code_challenge"):
                return self.reply(400, {"error": "invalid_request"})
            links = ""
            for name in USERS:
                code = secrets.token_urlsafe()
                codes[code] = (query["code_challenge"], name)
                answer = {"code": code} | ({"state": query["state"]} if "state" in query else {})
                link = html.escape(f"{REDIRECT_URI}/?{urlencode(answer)}")
                links += f'<p><a href="{link}">Log in as {name}</a></p>'
            return self.reply(200, f"<!doctype html><title>Fake OSM</title><h1>Fake OSM</h1>{links}", "text/html")

        if url.path == "/oauth/resource":
            if not self.user():
                return self.reply(401, {"error": "invalid_token"})
            return self.reply(200, {"status": True, "error": None, "data": USERS[self.user()]})

        self.reply(404, {"error": "not_found"})

    def do_POST(self):
        url = urlsplit(self.path)
        raw = self.rfile.read(int(self.headers.get("Content-Length", 0))).decode()
        form = {key: values[0] for key, values in parse_qs(raw).items()}

        if url.path == "/oauth/openid/token":
            challenge, name = codes.pop(form.get("code"), (None, None))  # each code works once
            digest = hashlib.sha256(form.get("code_verifier", "").encode()).digest()
            if challenge is None or base64.urlsafe_b64encode(digest).rstrip(b"=").decode() != challenge \
                    or form.get("client_id") != CLIENT_ID or form.get("redirect_uri") != REDIRECT_URI:
                return self.reply(400, {"error": "invalid_grant"})
            token = secrets.token_urlsafe()
            tokens[token] = name
            return self.reply(200, {"access_token": token, "token_type": "Bearer", "expires_in": 3600})

        if url.path == "/ext/members/contact/grid/" and parse_qs(url.query).get("action") == ["getMembers"]:
            if not self.user():
                return self.reply(401, {"error": "invalid_token"})
            known = (form.get("section_id"), form.get("term_id")) == ("102", str(TERM["term_id"]))
            return self.reply(200, {"status": True, "error": None, "data": MEMBERS if known else {}})

        self.reply(404, {"error": "not_found"})
