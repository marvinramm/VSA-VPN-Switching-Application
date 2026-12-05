# PS5 Moonlight Bridge (Docker für Unraid)

Spiele deine **PS5 (oder PS4) über Moonlight**, auf jedem Gerät, für das es Moonlight gibt:
Handy, Tablet, Fernseher, PC, Steam Deck, Apple TV, Nvidia Shield …

```
 PS5 ──Remote Play──▶ chiaki-ng ──▶ virtueller Bildschirm ──▶ Sunshine ──▶ Moonlight
  ▲                    (im Container auf dem Unraid-Server)                    │
  └──────────────────────── Controller-Eingaben ◀─────────────────────────────┘
```

Im Container laufen:

| Teil | Aufgabe |
|---|---|
| [chiaki-ng](https://github.com/streetpea/chiaki-ng) | Offener PlayStation-Remote-Play-Client: holt Bild und Ton von der PS5 |
| Xvfb + Openbox | Virtueller Bildschirm, auf dem chiaki-ng im Vollbild läuft |
| PulseAudio | Virtuelle Soundkarte: chiaki-ng spielt hinein, Sunshine nimmt sie auf |
| [Sunshine](https://github.com/LizardByte/Sunshine) | Streamt Bildschirm und Ton an Moonlight, legt virtuelle Controller an |
| Eingabe-Brücke | Überträgt Maus und Tastatur aus Moonlight auf den virtuellen Bildschirm |
| noVNC | Einrichtungsseite im Browser (PS5 registrieren, Einstellungen) |

Controller aus Moonlight werden von Sunshine als virtuelle Xbox-Controller angelegt,
chiaki-ng erkennt sie und gibt die Eingaben an die PS5 weiter.

---

## 1. Installation auf Unraid

### Variante A: Template (empfohlen)

1. Auf dem Unraid-Server im Terminal das Template in den Template-Ordner laden:
   ```bash
   wget -O /boot/config/plugins/dockerMan/templates-user/my-ps5-moonlight-bridge.xml \
     https://raw.githubusercontent.com/marvinramm/VSA-VPN-Switching-Application/main/ps5-moonlight-bridge/unraid/ps5-moonlight-bridge.xml
   ```
2. **Docker → Add Container → Template:** `ps5-moonlight-bridge` auswählen.
3. Mindestens **Sunshine Passwort** setzen, bei Bedarf **Auflösung** anpassen. **Apply**.

Das Template nutzt `Network: host` und `Privileged`: Remote Play findet die PS5 per
Broadcast im Heimnetz, Moonlight braucht viele Ports, und für die virtuellen
Controller werden `/dev/uinput` und `/dev/input` gebraucht.

### Variante B: Docker Compose (Compose-Manager-Plugin)

Siehe [`docker-compose.yml`](docker-compose.yml).

### Variante C: Image selbst bauen

```bash
cd ps5-moonlight-bridge
docker build -t ps5-moonlight-bridge .
```
Der Build holt automatisch die neuesten Releases von chiaki-ng und Sunshine.
Feste Versionen: `--build-arg CHIAKI_URL=<AppImage-URL> --build-arg SUNSHINE_URL=<deb-URL>`
(Sunshine-Paket für **Ubuntu 24.04 amd64**).

> **Fertiges Image:** Der GitHub-Workflow `.github/workflows/ps5-moonlight-bridge.yml`
> baut das Image bei jeder Änderung auf `main` (und wöchentlich für neue chiaki-ng- und
> Sunshine-Versionen) und veröffentlicht es als `ghcr.io/marvinramm/ps5-moonlight-bridge`.
> Nach dem ersten Lauf das Paket unter GitHub → *Packages* auf **Public** stellen,
> damit Unraid es ohne Login laden kann.

---

## 2. PS5 einmalig registrieren

1. Auf der PS5: **Einstellungen → System → Remote Play → Remote Play aktivieren**.
   Für Aufwecken aus dem Ruhemodus zusätzlich: **Einstellungen → System → Energiesparen →
   Im Ruhemodus verfügbare Funktionen → Mit dem Internet verbunden bleiben** und
   **Einschalten der PS5 über das Netzwerk aktivieren**.
2. In Unraid beim Container auf **WebUI** klicken (oder `http://<server-ip>:6080/vnc.html`).
   Dort ist chiaki-ng zu sehen.
3. In chiaki-ng die PS5 auswählen (wird im Netz gefunden) bzw. über **+** die IP eintragen.
4. **PSN-Konto-ID:** chiaki-ng kann sie über den PSN-Login selbst holen
   (Einstellungen → *PSN Account ID* / Login). 
5. Auf der PS5: **Einstellungen → System → Remote Play → Gerät verknüpfen**. Den 8-stelligen
   Code in chiaki-ng eingeben. Fertig: die PS5 ist registriert, die Daten liegen in
   `/mnt/user/appdata/ps5-moonlight-bridge`.
6. Den **Namen der PS5** aus chiaki-ng (z. B. `PS5-123`) und ihre **IP** notieren.
   Am besten der PS5 im Router eine feste IP geben.

Optional für den Direktstart: im Container die Variablen **PS5_HOST** (IP) und
**PS5_NICKNAME** (Name) eintragen. Dann startet die Moonlight-App „PS5 Remote Play“
sofort den Stream, ohne Menü.

---

## 3. Moonlight koppeln

1. Sunshine-Oberfläche öffnen: `https://<server-ip>:47990` (Zertifikatswarnung bestätigen),
   mit `SUNSHINE_USER` / `SUNSHINE_PASS` anmelden.
2. In Moonlight auf **+** tippen und die **IP des Unraid-Servers** eintragen
   (die automatische Suche klappt im Container oft nicht).
3. Moonlight zeigt eine PIN. In der Sunshine-Oberfläche unter **PIN** eingeben.
4. In Moonlight erscheinen zwei Apps:

| App | Was passiert |
|---|---|
| **PS5 Remote Play** | Mit `PS5_HOST` + `PS5_NICKNAME`: Stream zur PS5 startet sofort. Ohne: chiaki-ng-Menü |
| **chiaki-ng Menü** | Zeigt das Menü von chiaki-ng (Konsole wählen, Einstellungen) |

Beim Beenden der App in Moonlight wird der PS5-Stream geschlossen und chiaki-ng kehrt
ins Menü zurück. chiaki-ng lässt sich komplett mit dem Controller bedienen.

**Moonlight-Einstellungen:** Auflösung gleich `RESOLUTION` wählen (Standard 1080p) und
60 FPS. In chiaki-ng (Einstellungen) die Stream-Qualität der PS5 auf dieselbe Auflösung stellen.

---

## 4. Variablen

| Variable | Standard | Bedeutung |
|---|---|---|
| `RESOLUTION` | `1920x1080` | Größe des virtuellen Bildschirms |
| `NOVNC_PORT` | `6080` | Port der Einrichtungsseite |
| `VNC_PASSWORD` | – | Passwort für die Einrichtungsseite |
| `PS5_HOST` | – | IP der PS5 für den Direktstart |
| `PS5_NICKNAME` | – | Name der PS5 in chiaki-ng für den Direktstart |
| `PS5_PASSCODE` | – | Login-PIN des PS5-Benutzers, falls gesetzt |
| `SUNSHINE_USER` / `SUNSHINE_PASS` | – | Login der Sunshine-Oberfläche (Port 47990) |
| `SUNSHINE_NAME` | `PS5 Remote Play` | Name des Servers in Moonlight |
| `SUNSHINE_ENCODER` | automatisch | `software`, `vaapi` (Intel/AMD), `nvenc` (NVIDIA) |
| `SUNSHINE_GAMEPAD` | `x360` | Virtueller Controller: `x360`, `xone`, `ds4`, `ds5` |
| `VULKAN_DRIVER` | `software` | Vulkan für chiaki-ng: `software` (CPU, zuverlässig) oder `auto` |
| `INPUT_BRIDGE` | `true` | Maus/Tastatur aus Moonlight weitergeben |

Weitere Sunshine-Einstellungen (Bitrate usw.) in der Sunshine-Oberfläche; sie bleiben in
`/config/sunshine/sunshine.conf` gespeichert.

---

## 5. Grafikkarte nutzen (weniger CPU-Last)

Ohne GPU kodiert Sunshine per CPU (x264). Das geht, kostet aber je nach CPU 1–3 Kerne bei 1080p60.

**Intel iGPU / AMD:** Im Template bei *Intel/AMD GPU* `/dev/dri` eintragen und
`SUNSHINE_ENCODER=vaapi` setzen. Optional `VULKAN_DRIVER=auto` probieren (bleibt das Bild
schwarz, zurück auf `software`).

**NVIDIA** (Plugin „Nvidia-Driver“ installiert):
- *Extra Parameters:* `--runtime=nvidia`
- Variablen `NVIDIA_VISIBLE_DEVICES=all` und `NVIDIA_DRIVER_CAPABILITIES=all` hinzufügen
- `SUNSHINE_ENCODER=nvenc`

---

## 6. Fehlersuche

- **Logs:** Unraid → Docker → Container-Symbol → *Logs*. Ausführliche Logs in
  `/mnt/user/appdata/ps5-moonlight-bridge/logs/`.
- **Controller reagiert nicht:** Prüfen, ob `/dev/uinput` und `/dev/input` eingebunden
  sind und der Container *Privileged* ist. Im Log erscheint sonst eine Warnung.
  `SUNSHINE_GAMEPAD=x360` verwenden.
- **Schwarzes Bild in Moonlight:** Einrichtungsseite öffnen und prüfen, ob chiaki-ng
  läuft. Bei `VULKAN_DRIVER=auto` zurück auf `software`.
- **Kein Ton:** chiaki-ng muss auf die Ausgabe „PS5-Audio“ spielen (Standard).
- **PS5 wird nicht gefunden:** Container muss im Netzwerkmodus `host` laufen, PS5 und
  Unraid im selben Netz. Sonst die PS5-IP in chiaki-ng manuell eintragen.
- **Moonlight findet den Server nicht:** Server per IP hinzufügen.

## 7. Grenzen

- Das Bild wird zweimal kodiert (PS5 → chiaki-ng, dann Sunshine → Moonlight).
  Das kostet etwas Latenz (grob 20–40 ms) und Bildqualität gegenüber direktem Remote Play.
  Für schnelle Shooter ist direktes Remote Play besser.
- Remote Play liefert in der Regel höchstens 1080p; mehr bringt auch Moonlight nicht.
- `ds5` als Controller-Typ (Touchpad, Bewegungssensor) ist experimentell: er braucht
  zusätzlich `/dev/uhid` und funktioniert ohne udev im Container eventuell nicht vollständig.
- chiaki-ng ist ein inoffizielles Projekt; Sony kann Remote Play jederzeit ändern.
