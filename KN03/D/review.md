# KN03 D: Review des Datenbankservers

Die vorgegebene Konfiguration wurde nur gelesen und nicht ausgeführt.

## Kritisch: Datenbankport öffentlich erreichbar

Port 3306 ist für `0.0.0.0/0` offen. Damit können alle IPv4-Adressen versuchen, den Datenbankdienst zu erreichen. Die Anmeldung hängt zwar zusätzlich von der Datenbankauthentifizierung ab, aber die Angriffsfläche ist unnötig gross. Korrektur: Port 3306 nur für die Security Group des Anwendungsservers freigeben und den Datenbankserver in einem privaten Subnetz betreiben.

## Kritisch: Zugangsdaten im Code

Access Key und Secret Key stehen im Provider-Block. Das sind im Beispiel Platzhalter; echte Schlüssel könnten über Git veröffentlicht werden. Zudem fehlt bei temporären Learner-Lab-Credentials das Session-Token. Korrektur: Alle drei temporären Werte ausserhalb des Repos in `~/.aws/credentials` ablegen und im Provider keine Schlüssel angeben. Falls echte Schlüssel veröffentlicht werden, diese umgehend widerrufen beziehungsweise ersetzen.

## Hoch: SSH für das ganze Internet offen

Port 22 ist für `0.0.0.0/0` freigegeben. Dadurch kann jeder versuchen, sich per SSH anzumelden. Korrektur: SSH nur von der eigenen öffentlichen IP mit `/32` oder über einen gesicherten administrativen Zugang erlauben.

## Mittel: Falsche Region und ungeprüfte AMI

`eu-central-1` entspricht nicht der im Auftrag verwendeten Region `us-east-1`. AMI-IDs sind regionsgebunden; die vorgegebene ID muss für die Zielregion und Architektur geprüft werden. Korrektur: `us-east-1` und eine dort gültige, geprüfte Ubuntu-AMI verwenden.

## Mittel: Kein Datenbankdienst eingerichtet

Die Konfiguration startet eine EC2-Instanz, installiert oder konfiguriert aber weder MySQL noch MariaDB. Die Freigabe von Port 3306 allein erzeugt keinen Datenbankserver. Korrektur: Datenbankdienst zusätzlich sicher installieren und konfigurieren, einschliesslich Authentifizierung, Updates und Backups. Die Beispieldatei behandelt nur die Infrastruktur und führt diese Einrichtung nicht aus.

## Mittel: Ausgehender Verkehr uneingeschränkt

Die Security Group lässt ausgehend sämtliche Ziele und Protokolle zu. Das ist für einen Datenbankserver möglicherweise umfangreicher als nötig. Korrektur: Die tatsächlich benötigten Ziele und Ports ermitteln und ausgehende Regeln darauf beschränken; die Beispieldatei lässt sie bewusst offen, bis diese Anforderungen bekannt sind.

## Gering: Abweichender Instanztyp

Die Vorlage nutzt `t2.micro`, während KN03 für die Übungsinstanz `t3.micro` vorgibt. Das ist kein allgemeiner Sicherheitsfehler, aber eine Abweichung von der Aufgabenstellung. Korrektur: Für die Übung `t3.micro` verwenden und für einen realen Datenbankserver den Bedarf gesondert dimensionieren.
