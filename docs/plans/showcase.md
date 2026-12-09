# Demo-Buchungsseite (Showcase)

Eine öffentliche Buchungsseite zum Ausprobieren, ohne externen Kalender. Live unter `/studio`, verlinkt von `/bookdesk24` über "See a booking page".

## Wie sie funktioniert

Eine Brand-Datei (`deploy/brands/<key>.json`, auf dem Server `/opt/spv-booking/deploy/brands/`) trägt `"showcase": true`. Das Profil, dessen Benutzername die Brand nennt, ist dann die Showcase-Seite. Der Code dafür ist `Tymeslot.Demo.Showcase`, der konfigurierte Demo-Provider.

| Was | Verhalten auf der Showcase-Seite |
| --- | --- |
| Bereitschaft | Die Seite gilt ohne verbundenen Kalender als bereit (`LinkAccessPolicy.check_public_readiness/1`). |
| Zeiten | Aus den Wochenzeiten, Puffern und der Vorlaufzeit des Profils. Der Kalender des Gastgebers wird nie gelesen (`Availability.Offer.HostCalendar`). |
| Buchung | Geht an `Bookings.DemoOrchestrator`: keine Buchung gespeichert, kein Job, keine E-Mail, kein Kalendereintrag, kein Videoraum. Die Seite zeigt danach den Hinweis "Demo: ...". |
| Fußzeile | "Powered by" führt auf `/bookdesk24`. |

Jedes andere Profil verhält sich wie im Kern (`Tymeslot.Demo.NoOp`). Ohne Brand mit `showcase` ändert sich nichts, und `/bookdesk24` zeigt keinen Demo-Button.

## Daten der Demo

Die Seite gehört dem Konto des Benutzernamens `studio`. Inhalt und Zeiten stehen in der Datenbank (Profil, Meeting-Typen, Wochenzeiten), nicht in der Brand-Datei. Die Brand-Datei bestimmt Name, Rolle und Texte der Marke. Ein neues Konto bekommt dieselbe Einrichtung über die Oberfläche des Dashboards.

Der Free-Tarif erlaubt zwei Meeting-Typen. Die Demo nutzt genau diese zwei.

## Abschalten

`"showcase": false` oder die Zeile entfernen. Die Seite zeigt dann wieder den Hinweis, dass kein Kalender verbunden ist, und der Demo-Button auf `/bookdesk24` verschwindet. Es ist weder ein Neustart noch ein Löschen nötig; die Brand-Dateien werden alle fünf Sekunden neu gelesen.
