# spv-booking: main ziehen, starten, prüfen, zurück

Der Checkout auf dem Server ist `/opt/spv-booking`. Compose und die Marken liegen in `/opt/spv-booking/deploy`. Das Compose-Projekt heißt `spv-booking`. Die Anwendung hört nur auf `127.0.0.1:4473`. Postgres ist nicht veröffentlicht. Secrets stehen nur in `/opt/spv-booking/deploy/.env`. Die Vorlage ohne echte Werte ist `deploy/env.example`.

Es wird kein Volume gelöscht.

## Image bauen und ausrollen (Stand 2026-12-07)

Auf dem Server wird nicht gebaut und nichts aus einer Registry gezogen. Das Image entsteht auf einer Arbeitsmaschine aus einem `main`-Commit und wird per `docker save | ssh docker load` übertragen. `deploy/.env` setzt `SPV_BOOKING_IMAGE=spv-booking:local`. Ein Deploy heißt also: `spv-booking:local` neu taggen und den Dienst `app` neu erstellen. Die Serveruhr läuft auf UTC.

SSH: `ssh -o BatchMode=yes -i ~/.ssh/spv_crm root@37.27.9.176` (unten `$SSH`).

### 1. Bauen (Arbeitsmaschine)

```sh
SHA=<voller main-SHA>; S=${SHA:0:8}
git clone https://github.com/froehlichmarkus-spv/scalepoint-booking.git src
cd src && git checkout "$SHA"
docker build -f Dockerfile.docker -t "spv-booking:$S" . > "../build-$S.log" 2>&1   # Standardziel (release), etwa 5 Minuten
```

### 2. Übertragen (berührt die laufende App nicht)

```sh
docker save "spv-booking:$S" | gzip -1 | $SSH 'gunzip | docker load'
```

### 3. Ausrollen (Server)

```sh
$SSH bash -s <<EOS
set -e; cd /opt/spv-booking/deploy
LIVE=<sha8 des laufenden Images>; TS=\$(TZ=Europe/Berlin date +%Y%m%d-%H%M)
docker tag spv-booking:local spv-booking:prev-\$LIVE            # Rollback-Tag
cp -p .env .env.bak-\$TS; cp -p compose.yml compose.yml.bak-\$TS
docker tag spv-booking:$S spv-booking:local
docker compose -p spv-booking -f compose.yml up -d --no-build --pull never app
EOS
```

Vorher prüfen, dass `spv-booking:local` wirklich das Image von `LIVE` ist (`docker image inspect -f '{{.Id}}'`). Werte aus `.env` nie ausgeben.

### 4. Prüfen

```sh
for p in /healthcheck /auth/login /bookdesk24; do
  curl -s -o /dev/null -w "$p %{http_code}\n" "https://book.scalepoint-ventures.com$p"
done
$SSH 'docker inspect -f "{{.RestartCount}} {{.State.Status}}" spv-booking-app'
```

Erwartet: dreimal `200`, `0 running`. In den ersten etwa 30 Sekunden antworten `/healthcheck` und `/auth/login` mit `502`, weil `start-docker.sh` zuerst migriert und die Marken seedet. Nach etwa 45 Sekunden erneut prüfen, erst dann über einen Rollback entscheiden.

Eingeloggte Plan-Seite ohne Passwort und ohne Formular: über `bin/tymeslot rpc` eine kurze Sitzung für den Testnutzer anlegen (`Tymeslot.Auth.Session.create_session/2`), das signierte Session-Cookie nur in eine Datei im Container schreiben, auf dem Server `curl -H "Cookie: _bookdesk_key=..." https://book.scalepoint-ventures.com/dashboard/plan` aufrufen, danach `Tymeslot.Auth.Session.delete_session/1` und die temporären Dateien löschen. Cookie und Token verlassen den Server nicht und werden nicht ausgegeben.

### 5. Zurück

```sh
$SSH 'cd /opt/spv-booking/deploy && docker tag spv-booking:prev-<LIVE> spv-booking:local && docker compose -p spv-booking -f compose.yml up -d --no-build --pull never app'
```

### Hinweise

- Die Image-ID unterscheidet sich zwischen Arbeitsmaschine und Server (Config- gegen Manifest-Digest). Nach Tag vergleichen.
- Ein Image belegt auf dem Server etwa 1,9 GB. Alte Tags nur nach ausdrücklichem OK löschen.
- `deploy/compose.yml` im Repo entspricht der Datei auf dem Server. Wer sie auf dem Server ändert, zieht das Repo im selben Zug nach.

## Migrationen

Der Container führt beim Start aus:

```sh
bin/tymeslot eval 'Tymeslot.Release.migrate()'
```

Das passiert, bevor der Server zuhört. Ein zweites Mal ist ungefährlich:

```sh
cd /opt/spv-booking/deploy
docker compose -p spv-booking -f compose.yml exec -T app bin/tymeslot eval 'Tymeslot.Release.migrate()'
```

## Healthcheck

Der Server betreibt die App derzeit ohne Container-Healthcheck (der Block in `deploy/compose.yml` ist auskommentiert). Von der Maschine aus:

```sh
curl -fsS http://127.0.0.1:4473/healthcheck
```

Eine Antwort `200` heißt, die Anwendung und die Datenbank antworten. Bei einem Fehler hier nicht weiter deployen.

## Rollback

Die Site aus Caddy nehmen, ohne die Datenbank zu löschen:

```sh
cd /opt/spv-booking
ops/rollback-caddy.sh
```

Container zusätzlich stoppen, Volumes behalten:

```sh
SPV_STOP_STACK=yes ops/rollback-caddy.sh
```

Ein älteres Image wieder einsetzen: siehe „Image bauen und ausrollen“, Schritt 5 (`spv-booking:prev-<sha>` auf `spv-booking:local` taggen, dann `app` mit `--no-build --pull never` neu erstellen). `deploy/.env` bleibt unverändert.

## Abrechnung einschalten

Die gemeinsame Abrechnung läuft auf `https://billing.scalepoint-ventures.com`. ScalePoint Booking legt keinen Stripe-Schlüssel ab und ändert `automatic_tax` nicht. Trial-Ende-Mails schickt die Abrechnung. Die alte Vorlage in dieser App bleibt aus, sobald der HTTP-Client aktiv ist.

In `/opt/spv-booking/deploy/.env` stehen nur die Namen. Die geheimen Werte kommen aus `/opt/growth-os-billing/.env` und gehören nicht ins Git und nicht in den Chat.

| Name in ScalePoint Booking | Wert |
| --- | --- |
| `GROWTH_OS_BILLING_URL` | `https://billing.scalepoint-ventures.com` |
| `GROWTH_OS_BILLING_API_KEY` | `MODULE_BOOKING_API_KEY` aus `/opt/growth-os-billing/.env` |
| `GROWTH_OS_BILLING_WEBHOOK_SECRET` | `MODULE_BOOKING_WEBHOOK_SECRET` aus derselben Datei |
| `PLANS_ENABLED` | `true` |

Auf dem Server, ohne die Werte auszugeben:

```sh
cd /opt/spv-booking/deploy
python3 - <<'PY'
import pathlib
src = pathlib.Path("/opt/growth-os-billing/.env").read_text().splitlines()
wanted = ("MODULE_BOOKING_API_KEY", "MODULE_BOOKING_WEBHOOK_SECRET")
found = {}
for line in src:
    if not line or line.startswith("#") or "=" not in line:
        continue
    name, value = line.split("=", 1)
    if name in wanted:
        found[name] = value.strip().strip('"').strip("'")
missing = [name for name in wanted if not found.get(name)]
if missing:
    raise SystemExit("missing " + ", ".join(missing))
env_path = pathlib.Path("/opt/spv-booking/deploy/.env")
text = env_path.read_text() if env_path.exists() else ""

def set_line(text, name, value):
    lines = text.splitlines()
    out = []
    found_name = False
    for line in lines:
        if line.startswith(name + "="):
            out.append(name + "=" + value)
            found_name = True
        else:
            out.append(line)
    if not found_name:
        if out and out[-1] != "":
            out.append("")
        out.append(name + "=" + value)
    return "\n".join(out) + "\n"

text = set_line(text, "GROWTH_OS_BILLING_URL", "https://billing.scalepoint-ventures.com")
text = set_line(text, "GROWTH_OS_BILLING_API_KEY", found["MODULE_BOOKING_API_KEY"])
text = set_line(text, "GROWTH_OS_BILLING_WEBHOOK_SECRET", found["MODULE_BOOKING_WEBHOOK_SECRET"])
text = set_line(text, "PLANS_ENABLED", "true")
env_path.write_text(text)
print("billing names written; values not printed")
PY
docker compose -p spv-booking -f compose.yml up -d --no-build
curl -fsS https://billing.scalepoint-ventures.com/healthz
curl -fsS http://127.0.0.1:4473/healthcheck
```

Sind URL und API-Key gesetzt, spricht die App mit `Tymeslot.Plans.BillingClient.HTTP`. Der Satz „Die Abrechnung von ScalePoint Booking ist noch nicht da“ erscheint nur, solange `GET /healthz` auf dem Billing-Host nicht mit 2xx antwortet. Webhooks kommen an `POST /webhooks/growth-os-billing`.

## Transaktionsmail über Resend

Die Anwendung bleibt auf SMTP, solange `RESEND_API_KEY` leer ist. Ein gesetzter Schlüssel in Produktion schaltet auf Resend um, auch wenn `EMAIL_ADAPTER` weiter `smtp` ist. Der Schlüssel darf nur senden. Die Anwendung ruft beim Start keine Domain-API auf.

Absender, wenn `MAIL_FROM` leer ist und Compose den Standard einsetzt: `ScalePoint Booking <noreply@scalepoint-ventures.com>`. Antworten gehen an `support@scalepoint-ventures.com` (`MAIL_REPLY_TO`). Ein Mandant mit eigenem Absendernamen behält diesen Namen. Die Domain `scalepoint-ventures.com` muss in Resend schon verifiziert sein. Der reine Sendeschlüssel kann das nicht prüfen.

Zustellung ist aus, solange `SEND_EMAILS` nicht `true` ist. Dann schreibt die Anwendung die Mail nur ins Log.

Umschalten auf dem Server:

```sh
# In /opt/spv-booking/deploy/.env eintragen. Den Wert nicht ins Repo schreiben.
# SEND_EMAILS=true
# RESEND_API_KEY=<sending-access key>

cd /opt/spv-booking/deploy
docker compose -p spv-booking -f compose.yml up -d --no-build --force-recreate app
```

SMTP-Variablen können stehen bleiben. Ohne `RESEND_API_KEY` sendet der nächste Start wieder über SMTP. `MAIL_FROM` und `MAIL_REPLY_TO` leer lassen heißt: die in Compose hinterlegten Standards. Wer den bisherigen Absender behalten will, setzt `MAIL_FROM` ausdrücklich.
