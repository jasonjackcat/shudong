# SPDX-License-Identifier: AGPL-3.0-or-later
"""Replace FluffyChat (and our old name 樹洞) in all ARB translation files with Wumii.

Run from the repo root:  python scripts/shudong/rebrand_strings.py
Safe to run again after merging upstream translations.
"""
import json
import pathlib
import re
from collections import OrderedDict

L10N = pathlib.Path("lib/l10n")
APP = "Wumii"
# Earlier names of this fork that should also be replaced
OLD_NAMES = ["樹洞"]
REPO = "https://github.com/jasonjackcat/shudong"

CUSTOM = {
    "en": {
        "inviteText": "{username} invited you to " + APP + ".\n1. Ask {username} for the app and your account\n2. Sign in\n3. Open the invite link:\n{link}",
        "possibleByYou": APP + " is a private chat app for friends, based on the open-source FluffyChat.",
        "appDescription": "A private, encrypted chat app for friends.",
    },
    "zh": {
        "inviteText": "{username} 邀請你使用 " + APP + "。\n1. 向 {username} 索取 App 與帳號\n2. 登入\n3. 開啟邀請連結：\n{link}",
        "possibleByYou": APP + " 是朋友之間的私人聊天 App，以開源的 FluffyChat 為基礎修改。",
        "appDescription": "朋友之間的私人加密聊天 App。",
    },
}
CUSTOM["zh_Hant"] = CUSTOM["zh"]


def fix(value: str) -> str:
    value = re.sub(r"https?://fluffychat\.im[^\s\"]*", REPO, value)
    value = re.sub(r"(?<![/\w.])fluffychat\.im", REPO, value)
    for old in OLD_NAMES:
        value = value.replace(old, APP)
    return value.replace("FluffyChat", APP).replace("Fluffychat", APP)


def main() -> None:
    changed = 0
    for path in sorted(L10N.glob("intl_*.arb")):
        lang = path.stem[len("intl_"):]
        data = json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=OrderedDict)
        for key, val in list(data.items()):
            if key.startswith("@") or not isinstance(val, str):
                continue
            new = CUSTOM.get(lang, {}).get(key, fix(val))
            if new != val:
                data[key] = new
                changed += 1
        path.write_text(json.dumps(data, ensure_ascii=False, indent=4) + "\n", encoding="utf-8")
    print(f"changed {changed} strings")


if __name__ == "__main__":
    main()
