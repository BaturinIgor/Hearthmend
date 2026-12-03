#!/usr/bin/env python3
"""Заявка на фичеринг (Featuring Nominations) в App Store Connect: черновик про декабрьские праздники в игре.
Отправить можно кнопкой в App Store Connect (Apps -> Featuring) или с --submit.

    python3 tools/asc_nomination.py [--submit]

Черновик с тем же именем второй раз не создается.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from asc_iap import app_id, call, errors, get_all, ok  # noqa: E402

NAME = "Hearthmend: December festivals"
DESCRIPTION = (
    "Hearthmend is a cozy merge-2 puzzle in pixel art by a solo developer: restore a forgotten village "
    "building by building, with no punishing timers. Recent updates added a living board where neighbouring "
    "items help each other, a hearth that ripens items, mending broken things and free placement of buildings. "
    "In December the village hosts four festivals: Harvest Festival, Lantern Night, Night of Lights and "
    "a holiday Fair by the Well. Localized in 13 languages."
)
NOTES = "Weekend festivals are open to every player from level 1, weekday events from level 4. No ads."


def main():
    app = app_id()
    have = [n for state in ("DRAFT", "SUBMITTED") for n in get_all(f"/v1/nominations?filter[state]={state}&limit=200")
            if n["attributes"].get("name") == NAME]
    if have:
        nid = have[0]["id"]
        print(f"Заявка уже есть: {have[0]['attributes'].get('state')}")
    else:
        s, d = call("POST", "/v1/nominations", {"data": {"type": "nominations", "attributes": {
            "name": NAME, "type": "NEW_CONTENT", "description": DESCRIPTION, "notes": NOTES,
            "publishStartDate": "2026-12-11T00:00:00.000Z", "deviceFamilies": ["IPHONE"],
            "locales": ["en-US", "ru", "uk", "de-DE", "fr-FR", "es-ES", "pt-BR", "it", "ja", "ko", "zh-Hans", "tr", "pl"],
            "hasInAppEvents": True, "preOrderEnabled": False,
            "submitted": False}, "relationships": {"relatedApps": {"data": [{"type": "apps", "id": app}]}}}})
        if not ok(s, d, "nominations"):
            sys.exit(f"Ошибок: {len(errors)}")
        nid = d["data"]["id"]
        print("Черновик заявки создан:", nid)
    if "--submit" in sys.argv:
        s, d = call("PATCH", f"/v1/nominations/{nid}", {"data": {"type": "nominations", "id": nid,
                                                                  "attributes": {"submitted": True}}})
        if ok(s, d, "nominations submit"):
            print("Заявка отправлена")
    if errors:
        sys.exit(f"Ошибок: {len(errors)}")


if __name__ == "__main__":
    main()
