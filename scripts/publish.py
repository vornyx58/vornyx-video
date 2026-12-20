#!/usr/bin/env python3
"""Pubblica UN video approvato su YouTube Shorts o Instagram Reels e riferisce l'esito a Cloudflare.

Lo avvia solo Cloudflare (vornyx-store), dopo aver verificato che il post è approvato e che il
contenuto è identico a quello approvato. Qui si ricontrolla l'impronta del file scaricato.
Le credenziali arrivano dai secret del repository e non vengono mai stampate.
"""
import hashlib, json, os, sys, time, urllib.error, urllib.parse, urllib.request

E = os.environ
POST_ID, PLATFORM = E["POST_ID"], E["PLATFORM"]
CALLBACK = "https://vornyx-store.vornyxstore.workers.dev/api/social/" + E["SOCIAL_CALLBACK_TOKEN"] + "/result"
IG_USER_ID = "17841421262526625"


def call(url, data=None, headers=None, method=None, timeout=120):
    req = urllib.request.Request(url, data=data, headers=headers or {}, method=method)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            body = r.read()
            return r.status, dict(r.headers), (json.loads(body) if body else {})
    except urllib.error.HTTPError as e:
        body = e.read()
        try:
            return e.code, dict(e.headers), json.loads(body)
        except ValueError:
            return e.code, dict(e.headers), {"raw": body[:300].decode("utf-8", "replace")}


def report(status, external_post_id="", error=""):
    print(f"Esito: {status} {external_post_id} {error[:200]}")
    code, _, body = call(CALLBACK, json.dumps({"post_id": POST_ID, "status": status, "external_post_id": external_post_id, "error": error[:450]}).encode(),
                         {"content-type": "application/json"}, "POST", 30)
    if code != 200:
        print("Cloudflare non ha registrato l'esito:", code, body)
        sys.exit(1)
    sys.exit(0 if status == "PUBLISHED" else 1)


def check_video():
    req = urllib.request.Request(E["VIDEO_URL"], headers={"user-agent": "vornyx-video"})
    with urllib.request.urlopen(req, timeout=120) as r:
        data = r.read()
    if hashlib.sha256(data).hexdigest() != E["VIDEO_SHA"]:
        report("BLOCKED", error="Il video scaricato è diverso da quello approvato: serve una nuova approvazione")
    return data


def youtube(data):
    code, _, tok = call("https://oauth2.googleapis.com/token", urllib.parse.urlencode({
        "client_id": E["YT_CLIENT_ID"], "client_secret": E["YT_CLIENT_SECRET"],
        "refresh_token": E["YT_REFRESH_TOKEN"], "grant_type": "refresh_token"}).encode(),
        {"content-type": "application/x-www-form-urlencoded"}, "POST", 30)
    if code != 200 or "access_token" not in tok:
        report("APPROVED", error="Accesso YouTube non riuscito (" + str(tok.get("error", code)) + "): nulla caricato")
    auth = {"authorization": "Bearer " + tok["access_token"]}
    meta = {"snippet": {"title": E["TITLE"][:100], "description": (E["CAPTION"] + "\n\n" + E["HASHTAGS"])[:4900], "categoryId": "22"},
            "status": {"privacyStatus": E["PRIVACY"], "selfDeclaredMadeForKids": False}}
    code, headers, body = call("https://www.googleapis.com/upload/youtube/v3/videos?uploadType=resumable&part=snippet,status&notifySubscribers=false",
                               json.dumps(meta).encode(), {**auth, "content-type": "application/json; charset=UTF-8",
                               "x-upload-content-type": "video/mp4", "x-upload-content-length": str(len(data))}, "POST", 60)
    location = headers.get("Location") or headers.get("location")
    if code != 200 or not location:
        msg = json.dumps(body)[:300]
        # Rifiuto prima del caricamento (quota): si può riprovare più tardi.
        if any(k in msg for k in ("quota", "rateLimit", "RESOURCE_EXHAUSTED")) or code == 429:
            report("APPROVED", error="Quota YouTube esaurita: nessun caricamento eseguito, si riproverà")
        report("APPROVED", error=f"YouTube ha rifiutato il caricamento ({code}): nulla caricato. {msg}")
    code, _, body = call(location, data, {**auth, "content-type": "video/mp4"}, "PUT", 600)
    if code in (200, 201) and body.get("id"):
        report("PUBLISHED", body["id"])
    report("ERROR", error=f"Esito incerto ({code}): controllare YouTube Studio prima di riprovare. " + json.dumps(body)[:250])


def instagram():
    auth = {"authorization": "Bearer " + E["IG_ACCESS_TOKEN"]}
    caption = (E["CAPTION"] + "\n\n" + E["HASHTAGS"])[:2200]
    code, _, c = call(f"https://graph.facebook.com/{IG_USER_ID}/media",
                      json.dumps({"media_type": "REELS", "video_url": E["VIDEO_URL"], "caption": caption, "share_to_feed": True}).encode(),
                      {**auth, "content-type": "application/json"}, "POST", 60)
    if not c.get("id"):
        report("APPROVED", error="Instagram ha rifiutato il video, nulla pubblicato: " + json.dumps(c)[:350])
    time.sleep(45)
    for _ in range(12):
        _, _, s = call(f"https://graph.facebook.com/{c['id']}?fields=status_code,status", headers=auth, timeout=30)
        st = str(s.get("status_code", ""))
        if st == "FINISHED":
            break
        if st in ("ERROR", "EXPIRED"):
            report("APPROVED", error=f"Elaborazione Instagram non riuscita ({st} {s.get('status', '')}): nulla pubblicato")
        time.sleep(20)
    else:
        report("APPROVED", error="Instagram non ha finito di elaborare il video: nulla pubblicato, si riproverà")
    code, _, p = call(f"https://graph.facebook.com/{IG_USER_ID}/media_publish", json.dumps({"creation_id": c["id"]}).encode(),
                      {**auth, "content-type": "application/json"}, "POST", 60)
    if p.get("id"):
        report("PUBLISHED", str(p["id"]))
    report("ERROR", error="Esito pubblicazione incerto: controllare il profilo Instagram prima di riprovare. " + json.dumps(p)[:300])


if __name__ == "__main__":
    try:
        video = check_video()
        youtube(video) if PLATFORM == "youtube" else instagram()
    except SystemExit:
        raise
    except Exception as e:  # nessun dettaglio sensibile: solo il tipo di errore
        report("ERROR", error=f"Errore imprevisto ({type(e).__name__}): controllare prima di riprovare")
