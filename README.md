# Autodarts NUC installatie

Voor een pc of NUC met **Ubuntu Desktop 22.04 of 24.04** en een 64-bit Intel- of AMD-processor. Deze installatie zet de officiële **Autodarts Headless** en **180 Hitters** op de machine en opent **Autodarts Play** automatisch in een gemaximaliseerd Chrome-venster. De oude Detection 1.x wordt niet meer gebruikt.

De merknaam en het model van de pc maken voor deze installatie niet uit. De huidige 180 Hitters-release is een `amd64`-pakket; ARM-computers en andere Linux-distributies zijn hiermee nog niet ondersteund. Een grafische Ubuntu Desktop-sessie, internetverbinding en voldoende USB-aansluitingen/bandbreedte voor de camera's zijn nodig. Een kale Ubuntu Server-installatie biedt geen scherm waarop Play of 180 Hitters kan openen.

## Voor klanten: pakket met plaatjes en stappenplan

1. Download [**Autodarts NUC met handleiding**](https://github.com/Axelman8/autodarts-nuc-installatie/releases/latest/download/Autodarts-NUC-met-handleiding.zip) op de NUC.
2. Open **Downloads**, dubbelklik op het ZIP-bestand en kies **Extract / Uitpakken**. Open de uitgepakte map.
3. Open **1-Handleiding-Autodarts-NUC.pdf** en volg de afbeeldingen en stappen. Het startbestand staat in dezelfde map.
4. Herstart de NUC wanneer de Terminal **Klaar** meldt. Log zo nodig in bij Autodarts Play met het eigen account van de klant.

De klant die de vorige versie al heeft uitgevoerd kan hetzelfde pakket opnieuw starten. De installer werkt 180 Hitters bij en herstelt op versie 1.9.91 de camera-invoer die na een korte onderbreking of bouncer kan stoppen. Ook blijft het spel op het NUC-scherm zichtbaar wanneer de telefoon de partij bedient.

Het [losse startbestand](https://github.com/Axelman8/autodarts-nuc-installatie/releases/latest/download/Start-Autodarts-NUC.desktop) blijft beschikbaar. Bij een losse download moet de klant zelf **Executable as Program** aanzetten, het bestand naar het bureaublad verplaatsen en daar **Allow Launching / Starten toestaan** kiezen. Opent het bestand in de teksteditor, dan is de installatie nog niet gestart.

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
- Installeert of actualiseert ook 180 Hitters via het officiele Linux-pakket, met controle van de download. Een bestaande aparte broninstallatie blijft behouden. 180 Hitters opent via de snelkoppelingen in een gemaximaliseerd venster met dezelfde knoppen. De bestaande automatische opstartkeuze en het lokale browserprofiel blijven behouden.
- Zet een **Autodarts Headless Updater** op het bureaublad.
- Verwijdert de oude menukeuze **Autodarts Browser** en bewaart de oude instellingen en startbestanden in een map `autodarts-kiosk-backup-...` in de thuismap.
- Laat camera-instellingen en bestaande browserprofielen staan. De installatie kopieert geen Autodarts-account van een andere NUC.

De klant koppelt zijn eigen bord en account. Als Ubuntu nog om het accountwachtwoord vraagt v��r het bureaublad verschijnt, is automatisch aanmelden een afzonderlijke Ubuntu-instelling. De headless service start wel zelfstandig.

