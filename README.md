# Autodarts NUC installatie

Voor een Ubuntu NUC met een Intel of AMD processor. Deze installatie zet de offici�le **Autodarts Headless** op de NUC en opent **Autodarts Play** automatisch in een gemaximaliseerd Chrome-venster. De oude Detection 1.x wordt niet meer gebruikt.

## Voor klanten: starten zonder terminalopdracht

1. Download [**Start Autodarts NUC installatie**](https://github.com/Axelman8/autodarts-nuc-installatie/releases/latest/download/Start-Autodarts-NUC.desktop) op de NUC.
2. Open **Downloads**. Klik met rechts op `Start-Autodarts-NUC.desktop`, kies **Eigenschappen** en zet **Executable as Program** aan. Sluit Eigenschappen.
3. Verplaats het bestand naar het **Bureaublad** (via **Move to... > Desktop** of door het te slepen).
4. Klik op het pictogram op het bureaublad met rechts en kies **Starten toestaan** (**Allow Launching**). Dubbelklik daarna op het pictogram.
5. Vul het **Ubuntu-wachtwoord** van deze NUC in en wacht tot de installatie klaar is.
6. Herstart de NUC. Log in bij Autodarts Play met het **eigen account van de klant** en koppel diens bord.

Opent het bestand in de teksteditor? Dan is stap 2 of 4 nog niet uitgevoerd; de installatie is nog niet gestart.

Een werkende internetverbinding is nodig. De installatie kan enkele minuten duren.

## Alternatief via Terminal

Download [herstel.sh](https://github.com/Axelman8/autodarts-nuc-installatie/releases/latest/download/herstel.sh) naar **Downloads** en voer uit:

```bash
bash ~/Downloads/herstel.sh
```

## Wat wordt ingesteld?

- Installeert Autodarts Headless via de [offici�le installer](https://docs.autodarts.com/getting-started/detection/headless-installation/).
- Laat de headless service automatisch opstarten, ook zonder aanmelding op het Ubuntu-bureaublad.
- Installeert Google Chrome en start Autodarts Play na aanmelden op het Ubuntu-bureaublad in een gemaximaliseerd venster. Via de knoppen bovenaan kun je het venster minimaliseren, kleiner maken of sluiten, ook met een touchscreen.
- Als 180 Hitters al op de NUC staat, opent ook dat via de bestaande snelkoppelingen in een gemaximaliseerd venster met dezelfde knoppen. De bestaande automatische opstartkeuze en het lokale browserprofiel blijven behouden.
- Zet een **Autodarts Headless Updater** op het bureaublad.
- Verwijdert de oude menukeuze **Autodarts Browser** en bewaart de oude instellingen en startbestanden in een map `autodarts-kiosk-backup-...` in de thuismap.
- Laat camera-instellingen en bestaande browserprofielen staan. De installatie kopieert geen Autodarts-account van een andere NUC.

De klant koppelt zijn eigen bord en account. Als Ubuntu nog om het accountwachtwoord vraagt v��r het bureaublad verschijnt, is automatisch aanmelden een afzonderlijke Ubuntu-instelling. De headless service start wel zelfstandig.

