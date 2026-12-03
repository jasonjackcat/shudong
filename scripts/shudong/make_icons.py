"""產生 ZUPI 圖示：紫到粉紅漸層底、白色圓頭 Z、右上角一顆黃色圓點。

用法：python scripts/shudong/make_icons.py
輸出到 assets/logo/img（給 flutter_launcher_icons 用）、assets/logo/mini（App 內使用）
與 Android 通知列圖示。之後執行：dart run flutter_launcher_icons
"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
IMG = ROOT / "assets" / "logo" / "img"
MINI = ROOT / "assets" / "logo" / "mini"

S = 2000          # 畫布大小（座標以 1000 為單位設計，再乘 2）
SS = 3            # 超取樣倍率，讓邊緣平滑
BG_A = (132, 94, 247)    # 左上：紫
BG_B = (240, 101, 170)   # 右下：粉紅
Z_COLOR = (255, 255, 255)
DOT_COLOR = (255, 214, 79)

# Z 的四個轉折點與筆畫粗細（1000x1000 座標）
Z_POINTS = [(270, 330), (690, 330), (290, 690), (710, 690)]
Z_WIDTH = 135
DOT = (782, 212, 52)      # 圓點中心 x, y 與半徑


def s(v):
    return int(v * 2 * SS)


def draw_mark(d, mono=False):
    """畫 Z 與圓點。內容在中心半徑 0.45 以內，符合自適應圖示的安全區。"""
    zc = (255, 255, 255, 255) if mono else Z_COLOR + (255,)
    dc = (255, 255, 255, 255) if mono else DOT_COLOR + (255,)
    for a, b in zip(Z_POINTS, Z_POINTS[1:]):
        d.line([(s(a[0]), s(a[1])), (s(b[0]), s(b[1]))], fill=zc, width=s(Z_WIDTH))
    r = Z_WIDTH / 2
    for x, y in Z_POINTS:
        d.ellipse([s(x - r), s(y - r), s(x + r), s(y + r)], fill=zc)
    x, y, r = DOT
    d.ellipse([s(x - r), s(y - r), s(x + r), s(y + r)], fill=dc)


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

    # Android 通知列圖示（白色剪影）
    res = ROOT / "android" / "app" / "src" / "main" / "res"
    for folder, px in [("mdpi", 24), ("hdpi", 36), ("xhdpi", 48), ("xxhdpi", 72), ("xxxhdpi", 96)]:
        mono.resize((px, px), Image.LANCZOS).save(res / f"drawable-{folder}" / "notifications_icon.png")

    print("icons written")


if __name__ == "__main__":
    main()
