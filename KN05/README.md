# KN05: Speicher als Code

## A: Das Persistenz-Experiment

Ich habe mit meiner [OpenTofu-Konfiguration](main.tf) eine Ubuntu-Instanz vom Typ `t3.micro` und eine Security Group für SSH erstellt. Mein [cloud-init-Template](cloud-init-template.yaml) richtet den Benutzer und die benötigte Software ein; meine temporären AWS-Credentials liegen ausserhalb des Repositories.

Auf der ersten Instanz habe ich die Datei `~/wichtig.txt` von Hand erstellt und ihren Inhalt zusammen mit dem Hostnamen angezeigt:

![Datei auf der ursprünglichen Instanz](img/Screenshot%202026-12-14%20085129.png)

Anschliessend habe ich die Instanz mit `tofu apply -replace="aws_instance.speicher"` ersetzt. Auf der neuen Instanz war die Datei nicht mehr vorhanden:

![Datei nach dem Ersetzen nicht vorhanden](img/Screenshot%202026-12-14%20085600.png)

In den Instanzdetails habe ich gesehen, dass für das Root-Volume **Bei Beenden löschen** aktiviert ist:

![Bei Beenden löschen ist aktiviert](img/Screenshot%202026-12-14%20090357.png)

Die Root-Disk ist technisch ein EBS-Volume und damit Blockspeicher. Bei meiner Instanz ist jedoch `delete_on_termination` aktiviert, weshalb AWS das Root-Volume beim Terminieren der Instanz entfernt. Die Ersatzinstanz erhält eine neue Root-Disk; meine dort manuell erstellte Datei ist deshalb verschwunden. Dieser Standard ist für ersetzbare Cloud-Instanzen sinnvoll: Nicht mehr benötigte Systemplatten bleiben nicht nach jedem Austausch zurück. Daten, die den Austausch überleben sollen, muss ich auf dafür vorgesehenem persistentem Speicher ablegen.

## B: Persistenter Speicher als Code

### B1: Separates EBS-Volume

Ich habe ein separates 5-GiB-Volume vom Typ `gp3` mit `aws_ebs_volume` erstellt und es mit `aws_volume_attachment` an die Instanz angeschlossen. Die Instanz ist auf `us-east-1a` festgelegt; das Volume übernimmt ihre Availability Zone. So kann ich es nach dem Ersetzen wieder an eine Instanz in derselben Zone anschliessen.

Mit `lsblk` habe ich das neue Volume als 5-GiB-Datenträger identifiziert und mit `lsblk -f` geprüft, dass noch kein Dateisystem erkannt wurde. Ich habe es einmalig mit `mkfs.ext4` formatiert, unter `/data` eingehängt und `Kundendaten Maerz` in `/data/wichtig.txt` gespeichert. Danach habe ich die Instanz erneut ersetzt und vorher im Plan kontrolliert, dass das separate Volume nicht gelöscht wird.

Auf der neuen Instanz habe ich das bestehende Volume ohne erneutes Formatieren eingehängt. `lsblk` zeigt den Mountpunkt `/data`; die Datei enthielt weiterhin meine Daten:

![Volume und Datei nach dem Ersetzen der Instanz](img/Screenshot%202026-12-14%20093335.png)

Ich darf auf dem bestehenden Datenvolume nicht nochmals `mkfs` ausführen, weil dabei das Dateisystem neu erstellt und vorhandene Daten zerstört beziehungsweise unzugänglich gemacht werden können. Das separate Volume überlebt den Instanzersatz, wird aber durch ein späteres `tofu destroy` dieses Projekts gelöscht.

### B2: S3-Objektspeicher

Ich habe den Bucket `kn05-lionel-20261214-346` in der AWS-Konsole erstellt und in meiner OpenTofu-Konfiguration mit `data "aws_s3_bucket"` referenziert. Die Datenquelle liest den bereits vorhandenen Bucket; sie verwaltet ihn nicht. Der Instanz habe ich das vorgegebene `LabInstanceProfile` zugewiesen und im cloud-init das Paket `awscli` ergänzt.

Nach dem dadurch ausgelösten Instanzersatz habe ich das bestehende Volume erneut eingehängt und meine Datei mit `aws s3 cp` in den Bucket kopiert:

![Erfolgreicher Upload nach S3](img/Screenshot%202026-12-14%20094122.png)

In der AWS-Konsole war die Datei anschliessend im Bucket sichtbar:

![Bucket mit wichtig.txt](img/Screenshot%202026-12-14%20094227.png)

Das Instance Profile stellt der Instanz temporäre Rollen-Credentials zur Verfügung. Ich muss dadurch keine persönlichen Zugangsdaten auf die Instanz kopieren oder in meinen Code schreiben; zudem werden die temporären Zugangsdaten automatisch erneuert. Welche Aktionen erlaubt sind, hängt von den Berechtigungen der Rolle ab.

## C: Speicherarten einordnen

| Speicher | Speichermodell | AWS-Dienst | Persistent? | Zugriffsklasse | Typischer Einsatz |
| --- | --- | --- | --- | --- | --- |
| Root-Disk | Blockspeicher | Amazon EBS | EBS ist persistent; meine Root-Disk wird beim Terminieren gelöscht | Hot | Betriebssystem und installierte Programme |
| `/data`-Volume | Blockspeicher | Amazon EBS | Ja, überlebt hier den Instanzersatz; nicht den Projekt-Destroy | Hot | Datenverzeichnis einer Datenbank |
| Bucket | Objektspeicher | Amazon S3 | Ja, unabhängig von der Instanz | Hier Hot: S3 Standard; andere Klassen für Warm/Cold verfügbar | Benutzer-Uploads und Backups |
| Gemeinsam genutztes Dateisystem | Dateispeicher | Amazon EFS | Ja, unabhängig von einzelnen Instanzen | Je nach Klasse Hot oder für seltenen Zugriff | Gemeinsamer NFS-Dateibaum für mehrere Instanzen |

**Profilbilder einer Web-App:** Ich wähle S3. Mehrere berechtigte Instanzen können auf dieselben Objekte zugreifen, und die Bilder bleiben bei einem Instanzersatz erhalten.

**MariaDB-Daten:** Ich wähle ein separates EBS-Volume mit Dateisystem, weil die Datenbank ihre Dateien laufend mit geringem Verzögerungsbedarf lesen und ändern muss. S3 ist Objektspeicher und kein direkt verwendbares Datenbank-Dateisystem; es eignet sich aber für Backups.

**Jahresabschlüsse:** Für zehn Jahre Aufbewahrung und sehr seltenes Lesen wähle ich S3 Glacier Deep Archive als Cold-Speicher. Der Abruf dauert länger und kann Kosten verursachen; diese Einschränkung passt zu selten benötigten Archivdaten.

Für die Einordnung von EFS habe ich die [AWS-Dokumentation zu gemeinsam genutztem Dateispeicher](https://docs.aws.amazon.com/efs/latest/ug/creating-using.html) verwendet. EFS ermöglicht mehreren EC2-Instanzen gleichzeitigen Zugriff auf einen gemeinsamen Dateibaum; S3 stellt dagegen Objekte bereit.

### Aufräumen

Ich habe `tofu destroy` ausgeführt. Dieser Befehl entfernt die von meinem Projekt verwalteten Ressourcen, einschliesslich des EBS-Volumes und seiner Daten. Den von OpenTofu nur referenzierten S3-Bucket habe ich anschliessend separat in der AWS-Konsole geleert und gelöscht.
