#!/usr/bin/env python3
"""In-App Events в App Store Connect по docs/listing/events.json.

    python3 tools/asc_events.py <папка с картинками event_media.py> [--submit [--send]]

Событие ищется по referenceName (поле ref): нового нет - создается, есть - обновляются даты и тексты.
На каждый язык - название, коротко и подробно, карточка 1920x1080 и страница 1080x1920 (загружаются,
только если их еще нет). Прошедшие события пропускаются. --submit кладет черновики в открытую заявку
на проверку (или новую): ее отправит tools/asc_release.py вместе с версией, одной заявкой. --send отправляет
заявку сразу, когда версии нет (события проходят ревью и без нее). Повторный запуск безопасен.
"""
import json
import os
import sys
from datetime import datetime, timedelta, timezone

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from asc_iap import app_id, call, errors, get_all, ok, rel, territories  # noqa: E402
from asc_shots import upload  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
EVENTS = json.load(open(os.path.join(HERE, "..", "docs", "listing", "events.json")))["events"]
# App Store показывает событие заранее, но не раньше чем за 14 дней до начала
PUBLISH_AHEAD = timedelta(days=14)
ASSETS = {"EVENT_CARD": "card", "EVENT_DETAILS_PAGE": "details"}


def iso(dt):
    return dt.strftime("%Y-%m-%dT%H:%M:%S.000Z")


def parse(s):
    return datetime.strptime(s, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc)


def schedule(ev, terr):
    start, end = parse(ev["start"]), parse(ev["end"])
    publish = max(datetime.now(timezone.utc) + timedelta(hours=1), start - PUBLISH_AHEAD)
    return [{"territories": terr, "publishStart": iso(publish), "eventStart": iso(start), "eventEnd": iso(end)}]


def sync_event(app, ev, terr, media, existing):
    attrs = {"referenceName": ev["ref"], "badge": ev["badge"], "purpose": ev["purpose"], "priority": ev["priority"],
             "primaryLocale": "en-US", "territorySchedules": schedule(ev, terr), "deepLink": ev["deepLink"],
             # участвовать можно бесплатно; пропуск события - необязательная покупка
             "purchaseRequirement": ev.get("purchaseRequirement", "NO_COST_ASSOCIATED")}
    have = existing.get(ev["ref"])
    if have:
        state = have["attributes"].get("eventState")
        if state not in (None, "DRAFT", "REJECTED"):
            print(f"{ev['ref']}: {state}, не трогаю")
            return None
        s, d = call("PATCH", f"/v1/appEvents/{have['id']}", {"data": {"type": "appEvents", "id": have["id"], "attributes": attrs}})
        if not ok(s, d, f"appEvents {ev['ref']}"):
            return None
        event_id = have["id"]
        print(f"{ev['ref']}: обновлено")
    else:
        s, d = call("POST", "/v1/appEvents", {"data": {"type": "appEvents", "attributes": attrs,
                                                       "relationships": {"app": rel("apps", app)}}})
        if not ok(s, d, f"appEvents {ev['ref']}"):
            return None
        event_id = d["data"]["id"]
        print(f"{ev['ref']}: создано")

    locs = {l["attributes"]["locale"]: l for l in get_all(f"/v1/appEvents/{event_id}/localizations")}
    for locale, (name, short, long_) in ev["texts"].items():
        t = {"name": name, "shortDescription": short, "longDescription": long_}
        loc = locs.get(locale)
        if loc:
            changed = {k: v for k, v in t.items() if loc["attributes"].get(k) != v}
            if changed:
                s, d = call("PATCH", f"/v1/appEventLocalizations/{loc['id']}",
                            {"data": {"type": "appEventLocalizations", "id": loc["id"], "attributes": changed}})
                ok(s, d, f"appEventLocalizations {ev['ref']} {locale}")
        else:
            s, d = call("POST", "/v1/appEventLocalizations", {"data": {"type": "appEventLocalizations",
                        "attributes": dict(locale=locale, **t), "relationships": {"appEvent": rel("appEvents", event_id)}}})
            if not ok(s, d, f"appEventLocalizations {ev['ref']} {locale}"):
                continue
            loc = d["data"]
        have_assets = set()
        for x in get_all(f"/v1/appEventLocalizations/{loc['id']}/appEventScreenshots"):
            state = ((x["attributes"].get("assetDeliveryState") or {}).get("state"))
            if state in ("UPLOAD_COMPLETE", "COMPLETE"):
                have_assets.add(x["attributes"].get("appEventAssetType"))
            else:
                # недогруженная картинка прошлого запуска: убрать и загрузить заново
                s, d = call("DELETE", f"/v1/appEventScreenshots/{x['id']}")
                ok(s, d, f"delete appEventScreenshots {ev['ref']} {locale}")
        for asset, suffix in ASSETS.items():
            path = os.path.join(media, f"{ev['art']}_{suffix}.png")
            if asset in have_assets or not os.path.exists(path):
                continue
            upload("appEventScreenshots", {"appEventLocalization": rel("appEventLocalizations", loc["id"])}, path,
                   {"appEventAssetType": asset})
    return event_id


def submit(app, event_ids, send):
    """Черновики событий - в открытую заявку на проверку (как в asc_release.submit) или в новую."""
    subs = [x for x in get_all(f"/v1/reviewSubmissions?filter[app]={app}&filter[platform]=IOS")
            if x["attributes"].get("state") == "READY_FOR_REVIEW"]
    if subs:
        sub = subs[0]["id"]
    else:
        s, d = call("POST", "/v1/reviewSubmissions", {"data": {"type": "reviewSubmissions", "attributes": {"platform": "IOS"},
                                                               "relationships": {"app": rel("apps", app)}}})
        if not ok(s, d, "reviewSubmissions"):
            return
        sub = d["data"]["id"]
    inside = {((i.get("relationships", {}).get("appEvent") or {}).get("data") or {}).get("id")
              for i in get_all(f"/v1/reviewSubmissions/{sub}/items?include=appEvent")}
    added = 0
    for eid in event_ids:
        if eid in inside:
            added += 1
            continue
        s, d = call("POST", "/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems",
                    "relationships": {"reviewSubmission": rel("reviewSubmissions", sub), "appEvent": rel("appEvents", eid)}}})
        added += ok(s, d, f"reviewSubmissionItems {eid}")
    print(f"Событий в заявке на проверку: {added}")
    if added and send:
        s, d = call("PATCH", f"/v1/reviewSubmissions/{sub}", {"data": {"type": "reviewSubmissions", "id": sub,
                                                                       "attributes": {"submitted": True}}})
        if ok(s, d, "reviewSubmissions submit"):
            print(f"На проверку отправлено событий: {added}")


def main():
    media = sys.argv[1]
    app = app_id()
    terr = territories()
    existing = {e["attributes"]["referenceName"]: e for e in get_all(f"/v1/apps/{app}/appEvents?limit=200")}
    now = datetime.now(timezone.utc)
    ids = []
    for ev in EVENTS:
        if parse(ev["end"]) <= now:
            print(f"{ev['ref']}: уже прошло, пропускаю")
            continue
        eid = sync_event(app, ev, terr, media, existing)
        if eid:
            ids.append(eid)
    if "--submit" in sys.argv and ids:
        submit(app, ids, "--send" in sys.argv)
    if errors:
        sys.exit(f"Ошибок: {len(errors)}")


if __name__ == "__main__":
    main()
