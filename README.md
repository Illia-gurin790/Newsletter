# Qualipet Newsletter-Simulation

## Auftrag 1: Dateianalyse

- `kontakte.csv` ist eine einfache CSV-Datei mit den Spalten `Name`, `E-Mail` und `Interessante Tierarten`. Die Spalten sind durch Semikolons getrennt. Mehrere Interessen stehen in derselben Spalte, durch Kommas getrennt (zum Beispiel `Katzen,Vögel`). Die vorliegenden Dateien enthalten keine in Anführungszeichen eingeschlossenen Felder.
- `aktionen.csv` verwendet ebenfalls Semikolons: `Tierart`, `Produkt`, `Rabatt` und `GueltigBis`. Das Datum ist im Format `TT.MM.JJJJ`.
- `mail-template.html` enthält den festen Markenauftritt, Begrüssung, Einleitung, Schluss und den Hinweis, dass es sich um eine Simulation handelt. Ersetzt werden `{{NAME}}`, `{{EMAIL}}`, `{{HEADER_BILD_PFAD}}` und `{{NEWSLETTER_INHALT}}`.
- Die sieben Tierarten-Dateien enthalten je einen festen Beschreibungstext, Tabellenkopf und Layout. `{{TIER_BILD_PFAD}}` sowie `{{AKTIONSZEILEN}}` sind dynamisch. `aktion-zeile.html` ist die Vorlage für jede Produkt-, Rabatt- und Gültigkeitsdatum-Zeile.
- Die gelieferten HTML-Dateien sind Vorlagen; die Datenquellen und Vorlagen werden durch das Skript nur gelesen und nicht verändert.

## Verzeichnisstruktur auf Linux

```text
/srv/marketing/
├── customers/
│   └── kontakte.csv
├── newsletters/
│   ├── aktionen.csv
│   ├── mail-template.html
│   ├── aktion-zeile.html
│   ├── hunde.html
│   ├── katzen.html
│   ├── voegel.html
│   ├── nager.html
│   ├── fische.html
│   ├── reptilien.html
│   ├── amphibien.html
│   └── images/                 # haustiere.jpg und <tierart>.jpg
└── outbox/                      # simulierte HTML-Mails als .txt
/var/log/marketing/
├── sending-newsletters-log.txt
└── customer-care-report.txt
```

Kundendatei und Marketinginhalte liegen getrennt in den vorgegebenen Service-Verzeichnissen; das Team erhält darauf nur Leserechte. Generierte Nachrichten gehören in die Outbox, Laufprotokoll und für Customer Care bestimmte Fehlerberichte nach `/var/log/marketing`. Die Bilddateien sind im Ausgangsmaterial nicht enthalten; für die Anzeige sind die oben genannten Bilder bereitzustellen. Bei mehreren Interessen werden die Tierart-Abschnitte in einer einzigen Nachricht kombiniert und ein allgemeines Titelbild `haustiere.jpg` verwendet.

Zusätzliche Laufzeitdateien sind die je Kunde erzeugte Newsletter-Datei, die Versand-/Fehler-Logdatei und der Customer-Care-Fehlerreport. Kurzlebige temporäre Dateien werden während der sicheren Dateierstellung verwendet und anschliessend entfernt.

## Auftrag 2: Ausführen

Das Skript `send-newsletters.sh` ist für Bash auf Linux ausgelegt und versendet keine E-Mails. Es erzeugt pro Kunde genau eine HTML-Nachricht als `<vorname-nachname>.txt`. Gültige Angebote werden anhand des Gültigkeitsdatums eingefügt. Ein bereits vorhandenes Ziel wird nicht überschrieben. Das Skript benötigt Bash, GNU `date`, `iconv`, `sed`, `tr` und übliche GNU/Linux-Dateiwerkzeuge.

```bash
chmod +x send-newsletters.sh
sudo ./send-newsletters.sh
```

Es erwartet die obigen festen Service-Pfade. Zum Testen dürfen die Pfade mit Umgebungsvariablen überschrieben werden, zum Beispiel `CUSTOMERS_CSV`, `NEWSLETTER_DIR`, `OUTBOX_DIR`, `LOG_DIR`, `LOG_FILE` und `CARE_REPORT`. Das Skript muss unter dem ausführenden Konto die Outbox und Logs beschreiben können. Es beendet sich mit Status `1`, wenn mindestens ein Datensatz nicht verarbeitet werden konnte; andere Kunden werden soweit möglich weiterverarbeitet.

## Auftrag 3: Fehlerbehandlung und Vorführung

Fehler mit Bezug zu einzelnen Kundendatensätzen und Rabattzeilen werden mit Zeilennummer bzw. Kundenangabe in `sending-newsletters-log.txt` protokolliert und an `customer-care-report.txt` gemeldet. Ein defekter Datensatz verhindert nicht die Verarbeitung der übrigen Kunden. Ungültige Interessen werden gemeldet; bekannte Interessen desselben Kunden werden weiterhin verarbeitet. Unbekannte neue Tierarten benötigen eine passende HTML-Vorlage und eine Erweiterung der Tierarten-Zuordnung im Skript.

Geeignete zusätzliche Fehlerszenarien zum Vorführen:

1. Ungültige E-Mail-Adresse oder fehlender Name: Datensatz wird gemeldet und übersprungen.
2. Unbekannte/neue Tierart: Fehlerreport; gültige übrige Interessen werden weiterhin verarbeitet.
3. Ausgabedatei existiert bereits: Datei wird nicht überschrieben, Fehler wird gemeldet.
4. Ungültiges Rabattdatum oder fehlerhafter Rabattdatensatz: Zeile wird gemeldet und nicht in die Mail übernommen.
5. Fehlende/unlesbare Vorlage oder CSV: Vorabprüfung bricht den Lauf mit Fehlerreport ab, statt unvollständige Nachrichten zu erstellen.

## Verarbeitungsgrenzen

Die CSV-Verarbeitung ist auf das gelieferte einfache Trennzeichenformat ausgelegt, nicht auf gequotete Felder mit eingebetteten Trennzeichen. Als Fehlerfall bei globalen Konfigurationsdateien stoppt das Skript vor dem Versand; fehlerhafte einzelne Aktionszeilen werden dagegen übersprungen. Die Quellen werden nicht korrigiert: Customer Care erhält die Fehlerangaben und pflegt Kundendaten ausserhalb dieses Skripts.
