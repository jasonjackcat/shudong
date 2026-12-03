"""把 App 介面的中文統一成繁體中文（台灣用語）。

1. intl_zh.arb（基本中文，簡體）整份轉成繁體：只要手機語系是中文，
   不管是 zh-CN、zh-TW 或 zh-HK，最後看到的都是繁體。
2. intl_zh_Hant.arb（繁體）缺少的字串，用轉換後的內容補齊，
   原本人工翻譯的繁體字串保留不動（PREFER_ZH 列出的例外會改用 zh 版本）。
   App 會把所有中文語系都對應到 zh_Hant（見 fluffy_chat_app.dart）。

用法：pip install opencc-python-reimplemented
      python scripts/shudong/zh_to_traditional.py
同步 FluffyChat 官方更新、翻譯檔有變動後，再執行一次即可。
"""
import json
from pathlib import Path

import opencc

L10N = Path(__file__).resolve().parents[2] / "lib" / "l10n"
conv = opencc.OpenCC("s2twp")

# intl_zh_Hant.arb 裡這些字串原本翻譯不完整（夾著英文），改用轉換後的 zh 版本
PREFER_ZH = ["searchChatsRooms", "searchForUsers", "noGoogleServicesWarning"]


def convert(value):
    if isinstance(value, str):
        return conv.convert(value)
    if isinstance(value, dict):
        return {k: convert(v) for k, v in value.items()}
    if isinstance(value, list):
        return [convert(v) for v in value]
    return value


def load(name):
    return json.loads((L10N / name).read_text(encoding="utf-8"))


def save(name, data):
    (L10N / name).write_text(
        json.dumps(data, ensure_ascii=False, indent=4) + "\n", encoding="utf-8"
    )


def main():
    zh = load("intl_zh.arb")
    zh_trad = {}
    for key, value in zh.items():
        # 只轉換要顯示的文字；@ 開頭的是說明資料，@@locale 必須維持 "zh"
        if key.startswith("@"):
            zh_trad[key] = value if key.startswith("@@") else convert(value)
        else:
            zh_trad[key] = convert(value)
    save("intl_zh.arb", zh_trad)

    hant = load("intl_zh_Hant.arb")
    added = 0
    for key, value in zh_trad.items():
        if key.startswith("@@") or key in hant:
            continue
        hant[key] = value
        if not key.startswith("@"):
            added += 1
    for key in PREFER_ZH:
        if key in zh_trad:
            hant[key] = zh_trad[key]
    save("intl_zh_Hant.arb", hant)

    total = sum(1 for k in zh_trad if not k.startswith("@"))
    print(f"intl_zh.arb：{total} 個字串轉成繁體")
    print(f"intl_zh_Hant.arb：補上 {added} 個缺少的字串")


if __name__ == "__main__":
    main()
