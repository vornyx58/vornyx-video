#!/usr/bin/env python3
"""Legge le statistiche dei post pubblicati (YouTube e Instagram) e le invia a Cloudflare.
Solo lettura sui social. Le credenziali arrivano dai secret del repository e non vengono stampate."""
import json, os, urllib.error, urllib.parse, urllib.request

E = os.environ
BASE = "https://vornyx-store.vornyxstore.workers.dev/api/social/" + E["SOCIAL_CALLBACK_TOKEN"]


def call(url, data=None, headers=None, method=None):
    req = urllib.request.Request(url, data=data, headers=headers or {}, method=method)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.status, json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        try:
            return e.code, json.loads(e.read())
        except ValueError:
            return e.code, {}


code, d = call(BASE + "/published")
posts = d.get("posts", []) if code == 200 else []
out = []

yt = [p for p in posts if p["platform"] == "YouTube Shorts"]
if yt and E.get("YT_REFRESH_TOKEN"):
    c, tok = call("https://oauth2.googleapis.com/token", urllib.parse.urlencode({
        "client_id": E["YT_CLIENT_ID"], "client_secret": E["YT_CLIENT_SECRET"],
        "refresh_token": E["YT_REFRESH_TOKEN"], "grant_type": "refresh_token"}).encode(),
        {"content-type": "application/x-www-form-urlencoded"}, "POST")
    if "access_token" in tok:
        ids = ",".join(p["external_post_id"] for p in yt[:50])
        c, v = call("https://www.googleapis.com/youtube/v3/videos?part=statistics&id=" + urllib.parse.quote(ids),
                    headers={"authorization": "Bearer " + tok["access_token"]})
        stats = {i["id"]: i.get("statistics", {}) for i in v.get("items", [])}
        for p in yt:
            s = stats.get(p["external_post_id"])
            out.append({"post_id": p["post_id"], "error": "Statistiche YouTube non disponibili"} if s is None else
                       {"post_id": p["post_id"], "views": int(s.get("viewCount", 0)), "likes": int(s.get("likeCount", 0)), "comments": int(s.get("commentCount", 0))})
    else:
        print("Accesso YouTube non riuscito:", tok.get("error"))

ig = [p for p in posts if p["platform"] == "Instagram Reels" and str(p["external_post_id"]).isdigit()]
if ig and E.get("IG_ACCESS_TOKEN"):
    auth = {"authorization": "Bearer " + E["IG_ACCESS_TOKEN"]}
    for p in ig[:50]:
        mid = p["external_post_id"]
        c, b = call(f"https://graph.facebook.com/{mid}?fields=id,like_count,comments_count", headers=auth)
        if not b.get("id"):
            out.append({"post_id": p["post_id"], "error": "Statistiche Instagram non disponibili"})
            continue
        c, ins = call(f"https://graph.facebook.com/{mid}/insights?metric=views,reach,shares,saved,ig_reels_avg_watch_time", headers=auth)
        m = {}
        for x in ins.get("data", []):
            val = x["values"][0]["value"] if x.get("values") else (x.get("total_value") or {}).get("value")
            m[x["name"]] = val
        row = {"post_id": p["post_id"], "likes": int(b.get("like_count", 0)), "comments": int(b.get("comments_count", 0))}
        for k in ("views", "reach", "shares", "saved"):
            if m.get(k) is not None:
                row[k] = m[k]
        if m.get("ig_reels_avg_watch_time") is not None:
            row["avg_watch_time"] = round(float(m["ig_reels_avg_watch_time"]) / 1000, 1)
        out.append(row)

c, r = call(BASE + "/stats", json.dumps({"stats": out}).encode(), {"content-type": "application/json"}, "POST")
print("Post letti:", len(out), "- Cloudflare:", c, r)
