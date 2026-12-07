# KN04: OpenTofu II – Netzwerk als Code

## A: Netzwerk verstehen und planen

Für diese Aufgabe verwende ich **Gruppe A**. Die Standard-VPC in meinem Learner Lab hat den IPv4-CIDR-Block `172.31.0.0/16`. Die sechs vorhandenen Subnetze decken zusammen den Bereich `172.31.0.0` bis `172.31.95.255` ab; der restliche VPC-Adressbereich ist nicht durch diese Subnetze belegt.

Mein geplantes Subnetz `172.31.101.0/24` umfasst die Adressen `172.31.101.0` bis `172.31.101.255` und überschneidet sich nicht mit diesen sechs Subnetzen. Die vorgesehenen privaten Adressen `172.31.101.10` für den Webserver und `172.31.101.20` für die interne Instanz liegen innerhalb dieses Bereichs.

![Netzwerkplan Gruppe A](img/netzwerkplan.svg)

Eine **VPC** ist ein virtuelles Netzwerk in AWS; ein **Subnetz** teilt dessen Adressbereich in einen kleineren Bereich auf. Eine private IP wird für die Kommunikation innerhalb des privaten Netzwerks verwendet. Eine öffentliche IP ermöglicht bei passendem Routing und passenden Regeln die Kommunikation über das Internet. Eine Elastic IP ist eine reservierte öffentliche IPv4-Adresse, die dem Konto zugeordnet bleibt, bis sie freigegeben wird; damit kann der Webserver auch nach einem Stop und Start unter derselben Adresse erreichbar bleiben.

## B: Das Netzwerk als Code

Mit meiner kommentierten [OpenTofu-Konfiguration](main.tf) habe ich das Subnetz, zwei Security Groups, zwei Ubuntu-Instanzen und die Elastic IP erstellt. Dafür habe ich die cloud-init-Dateien für den [Webserver](cloud-init-web.yaml) und den [internen Server](cloud-init-intern.yaml) verwendet. Auf dem Webserver wird Apache installiert; beide Templates enthalten `netcat-openbsd` und meinen Benutzer mit öffentlichen SSH-Schlüsseln.

### Datenquelle und Security Groups

Der Block `data "aws_vpc" "default"` liest die bereits vorhandene Standard-VPC. Ein `resource`-Block beschreibt dagegen eine Ressource, die OpenTofu verwaltet, beispielsweise das neue Subnetz. Im Plan wird angezeigt, dass die Datenquelle gelesen wird (`Reading...` / `Read complete`); die VPC zählt dabei nicht als neu zu erstellende Ressource.

SG-Web erlaubt eingehend SSH auf Port 22 und HTTP auf Port 80. SG-Intern erlaubt SSH auf Port 22 und Datenbankzugriff auf Port 3306 ausschliesslich von SG-Web. Die Beschränkung auf SG-Web ist enger als eine Freigabe für das gesamte Subnetz: Andere Instanzen im Subnetz erhalten dadurch nicht automatisch Zugang zum Datenbankport. SSH von überall entspricht der Übungsvorgabe; für einen praktischen Betrieb sollte der administrative Zugriff stärker eingeschränkt werden.

### Apply und Funktionstests

Mit `tofu apply` habe ich sechs Ressourcen erstellt. OpenTofu gab die Elastic IP sowie die beiden privaten IPs aus:

![Apply-Zusammenfassung und IP-Outputs](img/Screenshot%202026-12-07%20104629.png)

Als ich `http://32.200.52.114/` aufrief, erschien die Apache-Startseite. Zuvor war die Adresse durch FortiGuard blockiert worden; der Screenshot zeigt meinen späteren erfolgreichen Abruf.

![Apache-Startseite mit URL](img/Screenshot%202026-12-07%20122851.png)

Ich konnte mich als `lionel` mit dem privaten Schlüssel `lionel1.pem` per SSH auf dem Webserver anmelden:

![SSH-Login auf den Webserver](img/Screenshot%202026-12-07%20105119.png)

Vom Webserver aus erreichte ich mit `nc -zv 172.31.101.20 22` die interne Instanz über deren private IP:

![Erfolgreicher interner Verbindungstest](img/Screenshot%202026-12-07%20105310.png)

Mein Negativtest `Test-NetConnection -ComputerName 44.204.26.239 -Port 3306` vom Laptop endete mit Timeout und `TcpTestSucceeded: False`. Die überprüfte öffentliche IP war in den Details der internen Instanz zusammen mit ihrer privaten IP sichtbar. Ein Timeout allein beweist nicht, welches Glied der Verbindung blockiert; die konfigurierte Security Group erlaubt den Port 3306 nur von SG-Web, und ich hatte auf der Instanz noch keine Datenbank installiert.

![Öffentliche und private IP der internen Instanz](img/Screenshot%202026-12-07%20111327.png)
![Negativtest auf Port 3306](img/Screenshot%202026-12-07%20111720.png)

Auf meinem Screenshot der Instanzdetails sind die IP-Adressen und mein AWS-Benutzer sichtbar; der Instanzname beziehungsweise die Instanz-ID ist jedoch abgeschnitten.

## C: Stop und Start – IP-Adressen vergleichen

Ich habe beide KN04-Instanzen gestoppt und anschliessend wieder gestartet. Dabei habe ich folgende Werte notiert:

| Adresse | Vorher | Nachher | Ergebnis |
| --- | --- | --- | --- |
| Webserver, privat | `172.31.101.10` | `172.31.101.10` | unverändert |
| Webserver, Elastic IP | `32.200.52.114` | `32.200.52.114` | unverändert |
| Intern, privat | `172.31.101.20` | `172.31.101.20` | unverändert |
| Intern, öffentliche IP | `44.204.26.239` | `3.92.185.142` | geändert |

![Vor dem Stop notierte Adressen](img/Screenshot%202026-12-07%20112230.png)
![Beide KN04-Instanzen gestoppt](img/Screenshot%202026-12-07%20112428.png)
![Nach dem Start notierte Adressen](img/Screenshot%202026-12-07%20112652.png)

Die privaten IP-Adressen bleiben beim Stop und Start den Netzwerkschnittstellen zugewiesen. Die Elastic IP bleibt reserviert und mit dem Webserver verbunden. Die automatisch zugewiesene öffentliche IP der internen Instanz wird beim Stop freigegeben und beim erneuten Start neu zugewiesen; dabei kann sie sich ändern.

Die Instanzdetails des Webservers zeigen das erstellte Subnetz `Sub-KN04-A` und dessen Subnetz-ID:

![Subnetz-ID des Webservers](img/Screenshot%202026-12-07%20112915.png)

Meine Vorher-/Nachher-Screenshots zeigen die notierten IPs neben der Instanzliste; die IP-Spalten der AWS-Liste sind nicht gleichzeitig sichtbar. Der Screenshot im gestoppten Zustand zeigt den Status, aber keine IP-Spalten.

Nach den Tests habe ich die KN04-Umgebung mit `tofu destroy` entfernt. In der AWS-Konsole habe ich geprüft, dass die Elastic IP nicht mehr aufgeführt ist.
