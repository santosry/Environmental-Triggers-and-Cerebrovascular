# Compõe a Figura 1 em painel 2x2 a partir das figuras A-D.
from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
fig = Path(__file__).resolve().parent.parent / "outputs" / "figures"
files = ["figura1_exposicao_resposta.png", "figura2_forest.png",
         "figura4_extremos.png", "figura_painel_d.png"]
labels = list("ABCD")
cell = (1800, 1200)
final = Image.new("RGB", (cell[0] * 2, cell[1] * 2), "white")
try:
    font = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 80)
except Exception:
    font = ImageFont.load_default()
for i, (f, lab) in enumerate(zip(files, labels)):
    im = Image.open(fig / f).convert("RGB")
    im.thumbnail((cell[0] - 60, cell[1] - 80), Image.LANCZOS)
    x = (i % 2) * cell[0] + (cell[0] - im.width) // 2
    y = (i // 2) * cell[1] + (cell[1] - im.height) // 2 + 20
    final.paste(im, (x, y))
    d = ImageDraw.Draw(final)
    d.text(((i % 2) * cell[0] + 20, (i // 2) * cell[1] + 10), lab,
           fill="black", font=font)
final.save(fig / "figura1_painel.png", dpi=(300, 300))
print("Figura 1 em painel gerada")
