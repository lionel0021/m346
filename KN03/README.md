# KN03: OpenTofu I – Infrastruktur als Code

## A: Setup und OpenTofu-Zyklus

OpenTofu wurde unter Windows installiert. Die temporären Learner-Lab-Credentials liegen ausserhalb des Repositories in der Datei `.aws/credentials` und werden nach jedem Lab-Start erneuert. Die [.gitignore](.gitignore) schliesst unter anderem den lokalen State und das Provider-Verzeichnis aus.

![Installierte OpenTofu-Version](img/Screenshot%202026-11-30%20082713.png)

Für den ersten Zyklus habe ich eine Security Group für SSH (TCP 22) und HTTP (TCP 80) erstellt. Die [Konfiguration aus A2](A2/main.tf) trägt den Namen `KN03-SG-Lionel`. `tofu init` lädt den Provider, `tofu plan` zeigt die geplanten Änderungen, `tofu apply` führt sie aus und `tofu destroy` entfernt die verwaltete Infrastruktur.

![Erster Plan: Security Group wird erstellt](img/Screenshot%202026-11-30%20090934.png)
![Zusammenfassung des ersten Plans](img/Screenshot%202026-11-30%20090942.png)
![Security Group in der AWS-Konsole](img/Screenshot%202026-11-30%20091636.png)

Nach dem erfolgreichen Apply zeigte ein erneutes `tofu plan`, dass die Infrastruktur der Konfiguration entspricht und keine Änderungen nötig sind. OpenTofu vergleicht den gewünschten Zustand mit dem tatsächlichen Zustand und schlägt nur Unterschiede vor. Ein einfaches Bash-Skript führt dagegen seine Befehle erneut aus; ohne eigene Prüfungen ist es nicht automatisch idempotent. Nach einer Änderung der SSH-Beschreibung zeigte der Plan `0 to add, 1 to change, 0 to destroy`. Anschliessend wurde die Security Group mit `tofu destroy` entfernt und dies in der Konsole überprüft.

## B: Instanz, Security Group und cloud-init

Die [OpenTofu-Konfiguration](main.tf) erstellt eine `t3.micro`-Instanz mit Ubuntu in `us-east-1` und eine Security Group. Das [cloud-init-Template](cloud-init-template.yaml) richtet unter anderem den Benutzer `lionel` und dessen öffentliche SSH-Schlüssel ein. Die öffentliche IP wird als Output ausgegeben.

![Apply mit öffentlicher IP](img/Screenshot%202026-11-30%20093333.png)
![Erfolgreicher SSH-Login als lionel](img/Screenshot%202026-11-30%20093734.png)
![Durch cloud-init erstellte Datei](img/Screenshot%202026-11-30%20093815.png)

Die Instanz verweist über `aws_security_group.kn03.id` auf die Security Group. OpenTofu erkennt diese Abhängigkeit und erstellt deshalb zuerst die Security Group und danach die Instanz.

### Änderungen beobachten

Beim Ändern des Name-Tags zeigte der Plan ein `update in-place`: Die bestehende Instanz kann ihren Tag ändern, ohne ersetzt zu werden. Die Tag-Änderung wurde angewendet.

![Plan für die Tag-Änderung](img/Screenshot%202026-11-30%20094130.png)

Danach wurde das Paket `htop` im cloud-init-Template ergänzt. Der Plan zeigte `destroy and then create replacement`. Cloud-init richtet die Instanz beim ersten Start ein; die Konfiguration setzt ausserdem ausdrücklich `user_data_replace_on_change = true`. Deshalb ersetzt OpenTofu die Instanz bei einer Änderung von `user_data`, während ein Tag direkt geändert werden kann. Der Plan zur cloud-init-Änderung wurde betrachtet; danach wurde die Umgebung für C1 vollständig zerstört und mit dem geänderten Template neu erstellt.

![Plan für den Ersatz nach cloud-init-Änderung](img/Screenshot%202026-11-30%20094451.png)
![Weiterer Ausschnitt des Ersatzplans](img/Screenshot%202026-11-30%20101225.png)

## C: Reproduzierbarkeit und State

### C1: Löschen und wiederherstellen

Die Instanz und die Security Group wurden mit `tofu destroy` gelöscht und in AWS überprüft. Der Wiederaufbau mit `tofu apply` dauerte gemäss meiner Messung **20 Sekunden**. Für die manuelle Einrichtung im GUI muss ich meine eigene Zeitschätzung noch ergänzen. Der Code hält die Einstellungen fest und ermöglicht eine wiederholbare Einrichtung; dynamische Werte wie öffentliche IP-Adressen können sich trotzdem ändern.

### C2: Drift und State

Die wiederhergestellte Instanz wurde absichtlich in der AWS-Konsole terminiert. Beim nächsten Plan meldete OpenTofu, dass Objekte ausserhalb von OpenTofu geändert wurden; anschliessend wurde die Umgebung mit `tofu apply` wiederhergestellt. OpenTofu kennt die verwaltete Ressource aus dem State und fragt den aktuellen Zustand bei AWS ab. Der Vergleich mit der Konfiguration zeigt, dass die gewünschte Instanz fehlt und wiederhergestellt werden muss.

![Erkannte Änderung ausserhalb von OpenTofu](img/Screenshot%202026-11-30%20102013.png)

**Nachweis ergänzen:** Der vorhandene Screenshot zeigt die Drift-Meldung, aber nicht den vollständigen Plan mit dem Vorschlag zum Neuerstellen. Der weitere vorhandene Screenshot zeigt eine Änderung an einer bestehenden Instanz und belegt diesen Neuerstellungsvorschlag nicht eindeutig.

Der State gehört nicht ins Git-Repository, weil er sensible Ressourcenattribute enthalten kann und weil parallele oder versehentliche Änderungen am State die Zuordnung zwischen Konfiguration und realen Ressourcen beschädigen können. Ein versehentlich veröffentlichter oder verlorener State erschwert zudem die sichere Verwaltung der Infrastruktur.

## D: KI-Review

Die fremde Konfiguration wurde nicht ausgeführt. Die [Review mit Begründungen und Korrekturen](D/review.md) behandelt unter anderem öffentlich zugängliche Datenbank- und SSH-Ports, Zugangsdaten im Code und die falsche Region. Eine [korrigierte Beispielkonfiguration](D/korrigiert.tf) liegt im separaten Unterordner; sie ist ein Review-Beispiel und installiert noch keinen Datenbankdienst.
