"""產生 Wumii 圖示：橘色漸層底、白色對話泡泡做成貓臉（ii 是眼睛、ω 是嘴巴）。

用法：python scripts/shudong/make_icons.py
輸出到 assets/logo/img（給 flutter_launcher_icons 用）、assets/logo/mini（App 內使用）
與 Android 通知列圖示。之後執行：dart run flutter_launcher_icons
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
IMG = ROOT / "assets" / "logo" / "img"
MINI = ROOT / "assets" / "logo" / "mini"

S = 2000          # 畫布大小（座標以 1000 為單位設計，再乘 2）
SS = 3            # 超取樣倍率，讓邊緣平滑
BG_A = (255, 160, 90)    # 左上：橘
BG_B = (250, 100, 110)   # 右下：珊瑚紅
BUBBLE = (255, 255, 255)
FACE = (90, 40, 50)      # 眼睛與嘴巴：深咖啡紅

# 泡泡中心與半徑（1000x1000 座標），內容在中心半徑 0.45 以內，符合自適應圖示的安全區
CX, CY, R = 500, 490, 300
EYES = [(405, 395), (595, 395)]   # 眼睛中心（直立圓角長條）
EYE_W, EYE_H = 50, 104
MOUTH = (500, 525, 48, 26)        # ω 嘴巴：中心 x, y、單邊半徑、線寬


def s(v):
    return int(v * 2 * SS)


def draw_mark(d, mono=False):
    """畫泡泡與貓臉。mono=True 時臉部挖空成透明，用於單色與通知圖示。"""
    bc = (255, 255, 255, 255) if mono else BUBBLE + (255,)
    fc = (0, 0, 0, 0) if mono else FACE + (255,)
    d.ellipse([s(CX - R), s(CY - R), s(CX + R), s(CY + R)], fill=bc)

    # 左下角的尾巴
    def pt(deg, dist):
        a = math.radians(deg)
        return (CX + math.cos(a) * dist, CY + math.sin(a) * dist)
    tr = R * 0.11
    b1, b2, tip = pt(100, R * 0.8), pt(170, R * 0.8), pt(132, R * 1.13 - tr)
    d.polygon([(s(x), s(y)) for x, y in (b1, tip, b2)], fill=bc)
    d.ellipse([s(tip[0] - tr), s(tip[1] - tr), s(tip[0] + tr), s(tip[1] + tr)], fill=bc)

    for x, y in EYES:
        d.rounded_rectangle([s(x - EYE_W / 2), s(y - EYE_H / 2), s(x + EYE_W / 2), s(y + EYE_H / 2)],
                            radius=s(EYE_W / 2), fill=fc)
    mx, my, mr, mw = MOUTH
    # 兩段下半圓連成 ω，用圓頭筆畫畫，線條兩端是圓的
    pts = []
    for sx in (mx - mr, mx + mr):
        pts += [(sx - mr * math.cos(math.radians(t)), my + mr * math.sin(math.radians(t)))
                for t in range(0, 181, 6)]
    for a, b in zip(pts, pts[1:]):
        d.line([(s(a[0]), s(a[1])), (s(b[0]), s(b[1]))], fill=fc, width=s(mw))
    for x, y in pts:
        d.ellipse([s(x - mw / 2), s(y - mw / 2), s(x + mw / 2), s(y + mw / 2)], fill=fc)


def layer(mono=False):
    im = Image.new("RGBA", (S * SS, S * SS), (0, 0, 0, 0))
    draw_mark(ImageDraw.Draw(im), mono=mono)
    return im.resize((S, S), Image.LANCZOS)


def background():
    """左上到右下的斜向漸層。"""
    im = Image.new("RGBA", (S, S))
    d = ImageDraw.Draw(im)
    for i in range(2 * S - 1):
        t = i / (2 * S - 2)
        c = tuple(int(BG_A[k] * (1 - t) + BG_B[k] * t) for k in range(3)) + (255,)
        d.line([(i, 0), (0, i)], fill=c, width=2)
    return im


def rounded_mask(size, radius):
    m = Image.new("L", (size * SS, size * SS), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size * SS - 1, size * SS - 1], radius=radius * SS, fill=255)
    return m.resize((size, size), Image.LANCZOS)


def main():
    IMG.mkdir(parents=True, exist_ok=True)
    fg = layer()
    mono = layer(mono=True)
    bg = background()

    # 傳統圖示：圓角方形
    full = Image.alpha_composite(bg, fg)
    full.putalpha(rounded_mask(S, 460))
    full.save(IMG / "logo.png")

    # 自適應圖示的三層（ic_launcher.xml 已經內縮 16%，這裡不再縮小）
    fg.save(IMG / "logo_foreground.png")
    bg.save(IMG / "logo_background.png")
    mono.save(IMG / "logo_mono.png")

    # 網頁版與 App 內用的圖
    full.save(IMG / "logo_standalone.png")
    full.resize((500, 500), Image.LANCZOS).save(MINI / "logo_mini.png")
    mono.resize((500, 500), Image.LANCZOS).save(MINI / "logo_mono_mini.png")

    # Android 通知列圖示（白色剪影）。裁掉自適應圖示用的大片留白，
    # 讓剪影佔滿 24dp 圖示裡建議的 20dp 範圍（四周各留約 1/12），通知上看起來才不會太小。
    box = mono.getchannel("A").getbbox()
    mark = mono.crop(box)
    side = round(max(mark.size) * 12 / 10)
    notif = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    notif.paste(mark, ((side - mark.width) // 2, (side - mark.height) // 2))
    res = ROOT / "android" / "app" / "src" / "main" / "res"
    for folder, px in [("mdpi", 24), ("hdpi", 36), ("xhdpi", 48), ("xxhdpi", 72), ("xxxhdpi", 96)]:
        notif.resize((px, px), Image.LANCZOS).save(res / f"drawable-{folder}" / "notifications_icon.png")

    print("icons written")


if __name__ == "__main__":
    main()
