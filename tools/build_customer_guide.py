#!/usr/bin/env python3
"""Build the illustrated Dutch installation guide shipped in the release ZIP."""

from pathlib import Path

from PIL import Image
from reportlab.lib import colors
from reportlab.lib.enums import TA_LEFT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.pdfbase.pdfmetrics import stringWidth
from reportlab.pdfgen import canvas
from reportlab.platypus import Paragraph


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "output" / "pdf" / "1-Handleiding-Autodarts-NUC.pdf"
IMAGES = ROOT / "docs" / "images"
WIDTH, HEIGHT = A4
NAVY = colors.HexColor("#142a3b")
ORANGE = colors.HexColor("#f18b44")
PALE = colors.HexColor("#edf3f7")
TEXT = colors.HexColor("#1c2b36")
GREY = colors.HexColor("#667780")
WHITE = colors.white


def paragraph(pdf, text, x, top, width, size=13, leading=None, color=TEXT, bold=False):
    style = ParagraphStyle(
        name="body",
        fontName="Helvetica-Bold" if bold else "Helvetica",
        fontSize=size,
        leading=leading or size * 1.42,
        textColor=color,
        alignment=TA_LEFT,
    )
    block = Paragraph(text, style)
    _, height = block.wrap(width, 300)
    block.drawOn(pdf, x, top - height)
    return top - height


def rounded(pdf, x, y, w, h, fill, radius=12, stroke=None):
    pdf.setFillColor(fill)
    pdf.setStrokeColor(stroke or fill)
    pdf.roundRect(x, y, w, h, radius, fill=1, stroke=int(stroke is not None))


def label(pdf, text, x, y, size=13, bold=False, color=TEXT):
    pdf.setFont("Helvetica-Bold" if bold else "Helvetica", size)
    pdf.setFillColor(color)
    pdf.drawString(x, y, text)


def page(pdf, number, title, instruction):
    pdf.setFillColor(WHITE)
    pdf.rect(0, 0, WIDTH, HEIGHT, fill=1, stroke=0)
    pdf.setFillColor(NAVY)
    pdf.rect(0, HEIGHT - 113, WIDTH, 113, fill=1, stroke=0)
    rounded(pdf, 40, HEIGHT - 88, 52, 52, ORANGE, radius=13)
    pdf.setFont("Helvetica-Bold", 25)
    pdf.setFillColor(WHITE)
    digit = str(number)
    pdf.drawString(66 - stringWidth(digit, "Helvetica-Bold", 25) / 2, HEIGHT - 71, digit)
    label(pdf, title, 110, HEIGHT - 65, 20, True, WHITE)
    paragraph(pdf, instruction, 43, HEIGHT - 133, WIDTH - 86, 13.5)
    pdf.setStrokeColor(colors.HexColor("#d9e3e9"))
    pdf.line(42, 57, WIDTH - 42, 57)
    label(pdf, "AUTODARTS NUC  |  HANDLEIDING VOOR KLANTEN", 43, 41, 8, True, GREY)
    pdf.setFont("Helvetica", 8)
    pdf.setFillColor(GREY)
    pdf.drawRightString(WIDTH - 43, 41, f"{number} / 7")


def photo(pdf, filename, caption, max_height=500):
    path = IMAGES / filename
    with Image.open(path) as image:
        iw, ih = image.size
    h = min(max_height, (WIDTH - 110) * ih / iw)
    w = h * iw / ih
    x = (WIDTH - w) / 2
    y = 110
    pdf.drawImage(str(path), x, y, w, h, preserveAspectRatio=True, mask="auto")
    pdf.setStrokeColor(colors.HexColor("#cad6dd"))
    pdf.rect(x, y, w, h, fill=0, stroke=1)
    pdf.setFillColor(GREY)
    pdf.setFont("Helvetica", 9)
    pdf.drawCentredString(WIDTH / 2, 94, caption)


def file_tile(pdf, x, y, filename, icon_color, w=395, h=64):
    rounded(pdf, x, y, w, h, WHITE, 10, stroke=colors.HexColor("#cbd7de"))
    rounded(pdf, x + 12, y + 11, 42, 42, icon_color, 7)
    label(pdf, filename, x + 68, y + 25, 12, True)


def diagram_background(pdf, title="Bestanden"):
    rounded(pdf, 55, 150, WIDTH - 110, 460, PALE, 18)
    rounded(pdf, 70, 542, WIDTH - 140, 52, NAVY, 8)
    label(pdf, title, 90, 562, 15, True, WHITE)


def draw_page_one(pdf):
    page(pdf, 1, "Open het pakket", "Open <b>Downloads</b>. Dubbelklik op <b>Autodarts-NUC-met-handleiding.zip</b> en kies <b>Extract / Uitpakken</b> naar Downloads. Open daarna de uitgepakte map.")
    diagram_background(pdf, "Downloads")
    file_tile(pdf, 91, 435, "Autodarts-NUC-met-handleiding.zip", ORANGE)
    rounded(pdf, 348, 375, 134, 43, ORANGE, 9)
    label(pdf, "Uitpakken", 370, 390, 13, True, WHITE)
    pdf.setStrokeColor(ORANGE)
    pdf.setLineWidth(4)
    pdf.line(406, 431, 406, 421)
    pdf.line(399, 427, 406, 420)
    pdf.line(413, 427, 406, 420)
    label(pdf, "Na het uitpakken staan er twee bestanden:", 92, 323, 13, True)
    file_tile(pdf, 91, 240, "1-Handleiding-Autodarts-NUC.pdf", colors.HexColor("#d84949"))
    file_tile(pdf, 91, 166, "Start-Autodarts-NUC.desktop", colors.HexColor("#4d8cbf"))
    pdf.showPage()


def draw_page_two(pdf):
    page(pdf, 2, "Controleer uitvoeren", "Open de uitgepakte map. Klik met rechts op <b>Start-Autodarts-NUC.desktop</b> en kies <b>Eigenschappen</b>. Controleer of <b>Executable as Program</b> aan staat; zet hem zo nodig aan. Sluit Eigenschappen.")
    photo(pdf, "eigenschappen.jpg", "Echte klantfoto: de schakelaar staat hier nog UIT.")
    pdf.showPage()


def draw_page_three(pdf):
    page(pdf, 3, "Knip en plak", "Klik met rechts op <b>Start-Autodarts-NUC.desktop</b> en kies <b>Cut / Knippen</b>. Klik links op <b>Desktop / Bureaublad</b>. Klik op een lege plek met rechts en kies <b>Paste / Plakken</b>.")
    photo(pdf, "downloads-menu.jpg", "Echte klantfoto: Cut staat in het menu, Desktop links in beeld.")
    pdf.showPage()


def draw_page_four(pdf):
    page(pdf, 4, "Sta starten toe", "Ga naar het bureaublad. Klik met rechts op <b>Start-Autodarts-NUC.desktop</b> en kies <b>Allow Launching / Starten toestaan</b>. Het pictogram verandert dan in een gewone app-snelkoppeling.")
    diagram_background(pdf, "Bureaublad - voorbeeld")
    file_tile(pdf, 91, 456, "Start-Autodarts-NUC.desktop", colors.HexColor("#4d8cbf"))
    rounded(pdf, 142, 267, 300, 158, WHITE, 12, stroke=colors.HexColor("#b7c8d2"))
    label(pdf, "Openen", 164, 391, 13)
    label(pdf, "Knippen", 164, 356, 13)
    rounded(pdf, 153, 298, 278, 39, ORANGE, 6)
    label(pdf, "Allow Launching", 165, 312, 13, True, WHITE)
    label(pdf, "Schematische afbeelding van het rechtsklikmenu", 115, 214, 10, False, GREY)
    pdf.showPage()


def draw_page_five(pdf):
    page(pdf, 5, "Start de installatie", "Dubbelklik op de snelkoppeling op het bureaublad. Er opent een Terminal. Vul het <b>Ubuntu-wachtwoord van deze NUC</b> in als daarom wordt gevraagd. Tijdens het typen zie je geen tekens; dat is normaal.")
    rounded(pdf, 55, 235, WIDTH - 110, 360, NAVY, 17)
    rounded(pdf, 55, 545, WIDTH - 110, 50, colors.HexColor("#324b5d"), 17)
    label(pdf, "Terminal", 83, 563, 15, True, WHITE)
    label(pdf, "Autodarts NUC installeren", 84, 488, 17, True, WHITE)
    label(pdf, "[sudo] password for autodarts:", 84, 432, 15, False, WHITE)
    rounded(pdf, 84, 331, WIDTH - 168, 61, colors.HexColor("#203e52"), 8)
    paragraph(pdf, "Typ het wachtwoord en druk op <b>Enter</b>.<br/>Er verschijnen geen bolletjes of sterretjes.", 101, 374, WIDTH - 204, 12, color=WHITE)
    label(pdf, "Schematische afbeelding van de Terminal", 92, 201, 10, False, GREY)
    pdf.showPage()


def draw_page_six(pdf):
    page(pdf, 6, "Wacht op Klaar", "Wacht tot in de Terminal <b>==&gt; Klaar</b> staat. Druk dan op <b>Enter</b> om het venster te sluiten en <b>herstart de NUC</b>. Autodarts Play opent na het aanmelden automatisch.")
    rounded(pdf, 55, 255, WIDTH - 110, 334, NAVY, 17)
    rounded(pdf, 55, 540, WIDTH - 110, 49, colors.HexColor("#324b5d"), 17)
    label(pdf, "Terminal", 82, 558, 15, True, WHITE)
    label(pdf, "==> Autodarts Play instellen", 84, 483, 14, False, WHITE)
    label(pdf, "==> 180 Hitters installeren", 84, 441, 14, False, WHITE)
    label(pdf, "==> Klaar", 84, 388, 24, True, colors.HexColor("#74d5a4"))
    label(pdf, "Druk op Enter om dit venster te sluiten...", 84, 321, 12, False, WHITE)
    rounded(pdf, 102, 171, WIDTH - 204, 56, ORANGE, 10)
    label(pdf, "Herstart daarna de NUC", 146, 191, 15, True, WHITE)
    pdf.showPage()


def draw_page_seven(pdf):
    page(pdf, 7, "Opent het als tekst?", "Zie je de inhoud van <b>Start-Autodarts-NUC.desktop</b> in de teksteditor? Dan is de installatie <b>nog niet gestart</b>. Sluit de teksteditor en controleer stap 2 en stap 4.")
    photo(pdf, "teksteditor.jpg", "Echte klantfoto: dit is tekst, geen draaiende installatie.")
    pdf.showPage()


def main():
    OUT.parent.mkdir(parents=True, exist_ok=True)
    pdf = canvas.Canvas(str(OUT), pagesize=A4, pageCompression=1)
    pdf.setTitle("Autodarts NUC - handleiding voor klanten")
    pdf.setAuthor("Autodarts NUC installatie")
    for draw in (
        draw_page_one,
        draw_page_two,
        draw_page_three,
        draw_page_four,
        draw_page_five,
        draw_page_six,
        draw_page_seven,
    ):
        draw(pdf)
    pdf.save()
    print(OUT)


if __name__ == "__main__":
    main()
