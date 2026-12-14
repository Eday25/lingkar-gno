#!/usr/bin/env python3
"""Render demo/lingkar-demo.mp4: captioned slides + the real local e2e log.
No narration; every claim on screen is backed by the test suite / demo log."""
import subprocess, textwrap, os
from PIL import Image, ImageDraw, ImageFont

W, H = 1280, 720
BG, FG, ACC, DIM = (16, 20, 24), (238, 242, 245), (255, 190, 80), (150, 160, 170)
SANS = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
MONO = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"
OUT = os.path.join(os.path.dirname(__file__), "..", "demo")
os.makedirs(OUT, exist_ok=True)
TMP = "/tmp/lingkar-slides"; os.makedirs(TMP, exist_ok=True)

def slide(i, title, body, secs, mono=False):
    img = Image.new("RGB", (W, H), BG); d = ImageDraw.Draw(img)
    d.rectangle([0, 0, W, 10], fill=ACC)
    d.text((70, 60), title, font=ImageFont.truetype(BOLD, 52), fill=FG)
    y = 160
    font = ImageFont.truetype(MONO if mono else SANS, 27 if mono else 32)
    for para in body.split("\n"):
        if para == "":
            y += 22; continue
        for line in textwrap.wrap(para, width=52 if mono else 58) or [""]:
            d.text((70, y), line, font=font, fill=ACC if line.startswith(">>") else FG)
            y += 40 if mono else 46
    d.text((70, H - 60), "Lingkar · Gnome Tavern Hackathon · Gno.land Onyx testnet",
           font=ImageFont.truetype(SANS, 22), fill=DIM)
    p = f"{TMP}/slide{i:02d}.png"; img.save(p)
    return p, secs

slides = [
    slide(1, "Lingkar", "Rotating savings circles (arisan)\non Gno.land — with no treasurer.\n\nMillions save this way across Southeast Asia.\nIts weak point is trust: one person holds\nthe money, and early winners can vanish.", 9),
    slide(2, "Two rules fix it", "1. Bond = one contribution, escrowed\n   by the realm when you join.\n\n2. Miss a round and your bond pays your\n   share — the pot is always full. Empty\n   bond? Your own pot waits in escrow\n   until you replenish it.\n\nTaking an early pot and running now\ncosts exactly what running would save.", 12),
    slide(3, "How a circle runs", "CreateCircle + bond\nJoin + bond  ->  Start (rotation = join order)\nContribute every round\nSettleRound — anyone, after all paid\n   or the deadline passes\nReplenishBond — releases a held pot\n\nFinal round: bonds return automatically.\nNo owner. No admin key. No fee.", 11, mono=True),
    slide(4, "Live local run (gnodev)", ">> CreateCircle \"Warung Maju\" 1 GNOT\n>> bob Join · citra Join · Start\n-- round 1: bob misses, bond covers\n>> SettleRound  OK!  RoundSettled\n-- round 2: bob's pot held (empty bond)\n>> ReplenishBond  OK!  HeldPotReleased\n-- round 3: circle completes\n>> SettleRound  OK!  CircleCompleted", 12, mono=True),
    slide(5, "Proof", "gno test: 6/6 pass, lint clean (v1.8.1)\n- full 3-round cycle, bonds returned\n- miss covered by bond, held pot released\n- default with empty bond, 13 guard cases\n- leave / cancel refunds, Render\n\nEscrowOf(id) lets anyone audit solvency\nagainst RealmBalance(). Reputation\n(completed / on-time / late / defaults)\nis public across circles.", 12),
    slide(6, "Try it", "Realm: gno.land/r/g1dp0c4s4...par6l0/lingkar\nOnyx testnet (onyx-1)\n\nCode: github.com/Eday25/lingkar-gno\n\nBuilt with AI assistance, directed by\nEdi Sulistiyanto (Purworejo, Indonesia).\nTestnet only — no real funds.", 9),
]

concat = f"{TMP}/concat.txt"
with open(concat, "w") as f:
    for p, secs in slides:
        f.write(f"file '{p}'\nduration {secs}\n")
    f.write(f"file '{slides[-1][0]}'\n")
subprocess.run(["ffmpeg", "-y", "-f", "concat", "-safe", "0", "-i", concat,
                "-vf", "fps=30,format=yuv420p", "-c:v", "libx264", "-preset", "medium",
                "-movflags", "+faststart", f"{OUT}/lingkar-demo.mp4"],
               check=True, capture_output=True)
print("wrote", f"{OUT}/lingkar-demo.mp4")
