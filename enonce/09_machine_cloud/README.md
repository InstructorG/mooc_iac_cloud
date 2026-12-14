# Démo 09 — Déployer puis configurer automatiquement une machine cloud

## Objectif de la démo

Créer une machine virtuelle n'est qu'une partie de l'automatisation. Il faut également préparer le système au démarrage puis appliquer la configuration attendue.

Nous allons utiliser trois outils complémentaires :

```mermaid
flowchart TD
    T["Terraform : provisionnement réseau et VM"] --> C["cloud-init : initialisation au premier démarrage"]
    C --> A["Ansible : configuration système et applicative"]
    A --> N["Serveur Nginx opérationnel"]
```

À la fin de la démo, une instance EC2 Amazon Linux 2023 hébergera une page web accessible en HTTP. Terraform aura créé l'infrastructure, cloud-init aura préparé la machine et Ansible aura installé et configuré Nginx.

## Prérequis

- Terraform et AWS CLI installés et configurés avec les credentials du compte de formation
- Python 3, un client SSH et `curl` disponibles sur le poste
- Un terminal Bash sous Linux, macOS ou WSL
- Des permissions AWS pour créer les ressources VPC, EC2 et les paires de clés
- Les fichiers du dossier `10_machine_cloud`

Vérifier l'identité AWS :

```bash
aws sts get-caller-identity
```

> L'instance EC2, son stockage EBS et son adresse IPv4 publique peuvent générer des coûts. Exécuter le nettoyage à la fin de la démo. Le port HTTP est accessible publiquement pour cet exercice. Ne pas y héberger de données sensibles.

## Structure du projet

```mermaid
flowchart TD
    R["10_machine_cloud/"] --> T["terraform/"]
    R --> A["ansible/"]
    R --> G[".gitignore"]
    T --> M["main.tf"]
    T --> V["versions.tf"]
    T --> VA["variables.tf"]
    T --> O["outputs.tf"]
    T --> C["cloud-init.yaml"]
    A --> S["generate_inventory.sh"]
    A --> P["site.yml"]
```

Les commandes suivantes sont à exécuter dans le même terminal, en respectant les changements de répertoire indiqués.

---

# 1. Préparer l'infrastructure publique

L'architecture reprend les composants réseau des démos précédentes, avec une différence : l'instance doit pouvoir communiquer avec Internet pour installer des packages et recevoir des connexions HTTP et SSH.

```mermaid
flowchart TD
    I["Internet"] --- IG
    ADM["Poste : IP publique /32"] -->|SSH 22| SG
    I -->|HTTP 80| SG
    subgraph V["VPC : 10.50.0.0/16"]
        IG["Internet Gateway"] --- RT["Route table : 0.0.0.0/0 vers IGW"]
        RT --- S
        SG["Security Group"] --- EC2
        subgraph S["Subnet public : 10.50.1.0/24"]
            EC2["EC2 Amazon Linux 2023 : t3.micro, IP publique"]
        end
    end
```

Le Security Group appartient au VPC et est associé à l'instance. Le subnet est public parce que sa table de routage contient une route vers l'Internet Gateway. L'instance possède également une adresse IPv4 publique.

Se placer dans le dossier `terraform/` depuis la racine de la démo :

```bash
cd terraform
```

Le fichier `versions.tf` fourni déclare les providers AWS, TLS et Local :

```hcl
terraform {
  required_version = "~> 1.17.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.0"
    }
  }
}

provider "aws" {
  region = "eu-west-3"
}
```

Compléter `main.tf` avec les ressources réseau et la data source AMI. Utiliser les CIDR du schéma, les références entre ressources, une règle HTTP publique, une règle SSH limitée à `var.admin_cidr` et une règle egress autorisant le trafic sortant.

```hcl
data "aws_ami" "al2023" {
  most_recent = ........................................................
  owners      = ........................................................

  filter {
    name   = "name"
    values = ........................................................
  }
}

resource "aws_vpc" "main" {
  cidr_block           = ........................................................
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "mooc-config-vpc" }
}

resource "aws_subnet" "public" {
  vpc_id                  = ........................................................
  cidr_block              = ........................................................
  map_public_ip_on_launch = ........................................................

  tags = { Name = "mooc-config-public" }
}

resource "aws_internet_gateway" "main" {
  vpc_id = ........................................................

  tags = { Name = "mooc-config-igw" }
}

resource "aws_route_table" "public" {
  vpc_id = ........................................................

  tags = { Name = "mooc-config-public" }
}

resource "aws_route" "internet" {
  route_table_id         = ........................................................
  destination_cidr_block = ........................................................
  gateway_id             = ........................................................
}

resource "aws_route_table_association" "public" {
  subnet_id      = ........................................................
  route_table_id = ........................................................
}

resource "aws_security_group" "web" {
  name_prefix = "mooc-config-"
  description = "HTTP and restricted SSH for the MOOC demo"
  vpc_id      = ........................................................

  tags = { Name = "mooc-config-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  security_group_id = ........................................................
  cidr_ipv4         = ........................................................
  from_port         = ........................................................
  to_port           = ........................................................
  ip_protocol       = ........................................................
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  security_group_id = ........................................................
  cidr_ipv4         = ........................................................
  from_port         = ........................................................
  to_port           = ........................................................
  ip_protocol       = ........................................................
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = ........................................................
  cidr_ipv4         = ........................................................
  ip_protocol       = ........................................................
}
```

La route par défaut et la règle egress permettent à la machine de télécharger les packages nécessaires. Les règles ingress définissent les connexions autorisées vers la VM.

---

# 2. Limiter l'accès SSH à l'adresse de démonstration

Récupérer l'adresse IPv4 publique du poste depuis lequel Ansible sera exécuté :

```bash
MY_IP=$(curl -4 -fsS https://checkip.amazonaws.com)
echo "$MY_IP"
```

Le résultat doit être une adresse IPv4 publique non vide. En cas d'échec, ne pas poursuivre tant que l'adresse n'a pas été obtenue.

Le fichier `variables.tf` fourni contient :

```hcl
variable "admin_cidr" {
  type        = string
  description = "CIDR allowed to SSH to the demo instance"
}
```

Nous transmettrons la valeur `${MY_IP}/32` lors du plan et de l'application. Le suffixe `/32` désigne une seule adresse IPv4. Ainsi, SSH n'est pas ouvert à toutes les adresses Internet.

> Si votre adresse publique change pendant la démo, actualiser `MY_IP` et réappliquer Terraform avec le nouveau CIDR avant de poursuivre les connexions SSH.

---

# 3. Générer une clé SSH pour la démo

Terraform crée une paire de clés RSA, enregistre la clé publique dans AWS et écrit la clé privée dans un fichier local.

```mermaid
flowchart LR
    T["tls_private_key.demo"] -->|Clé publique| A["aws_key_pair.demo : AWS"]
    T -->|Clé privée| L["local_sensitive_file.private_key : demo-key.pem"]
    A --> E["EC2"]
    L --> C["Client SSH et Ansible"]
    C -->|Authentification SSH| E
```

Compléter `main.tf` avec une clé RSA de 4096 bits, la clé publique au format OpenSSH et la clé privée au format PEM. Utiliser un chemin absolu pour le fichier et des permissions `0600`.

```hcl
resource "tls_private_key" "demo" {
  algorithm = ........................................................
  rsa_bits  = ........................................................
}

resource "aws_key_pair" "demo" {
  key_name   = "mooc-iac-demo-key"
  public_key = ........................................................
}

resource "local_sensitive_file" "private_key" {
  content         = ........................................................
  filename        = ........................................................
  file_permission = ........................................................
}
```

Le chemin absolu permet à Ansible de retrouver la clé depuis un autre répertoire.

> Une clé générée par `tls_private_key` est aussi enregistrée dans le state Terraform. Le caractère sensible d'une valeur masque son affichage habituel, mais ne la retire pas du state. Ne pas partager le state ni la clé privée et ne pas les commiter dans Git. Le `.gitignore` fourni exclut les fichiers concernés. En production, privilégier une gestion des accès dédiée, par exemple AWS Systems Manager Session Manager.

---

# 4. Ajouter le bootstrap cloud-init

Le fichier `cloud-init.yaml` fourni sera transmis à EC2 via `user_data` et interprété par cloud-init dans la VM au premier démarrage.

```yaml
#cloud-config
package_update: true
packages:
  - python3

write_files:
  - path: /etc/mooc-bootstrap.txt
    permissions: '0644'
    content: |
      Machine initialisee par cloud-init.
      La configuration applicative sera realisee ensuite par Ansible.

runcmd:
  - [ sh, -c, 'echo cloud-init-ready > /tmp/cloud-init-ready' ]
```

Ce fichier actualise les informations des dépôts de packages, garantit la présence de Python 3, écrit un fichier de bootstrap dans `/etc/` et crée un marqueur dans `/tmp/`.

Compléter la dernière partie de `main.tf`. Utiliser l'AMI Amazon Linux 2023, le type `t3.micro`, le subnet public, le Security Group, la paire de clés et le fichier `cloud-init.yaml`.

```hcl
resource "aws_instance" "web" {
  ami                         = ........................................................
  instance_type               = ........................................................
  subnet_id                   = ........................................................
  vpc_security_group_ids      = ........................................................
  associate_public_ip_address = ........................................................
  key_name                    = ........................................................
  user_data                   = ........................................................
  user_data_replace_on_change = true

  # Le réseau doit être opérationnel dès le premier démarrage.
  depends_on = [
    aws_route.internet,
    aws_route_table_association.public,
    aws_vpc_security_group_egress_rule.all
  ]

  tags = {
    Name = "mooc-iac-config-web"
  }
}
```

La fonction `file()` lit le fichier local pour transmettre son contenu à EC2. Les dépendances explicites sur le routage et la règle egress évitent de lancer la VM avant que ces composants réseau soient créés.

`user_data_replace_on_change = true` demande le remplacement de l'instance si le contenu de `user_data` change. Cela permet de rejouer le bootstrap sur une nouvelle machine, mais peut entraîner une interruption et une perte de données locales à l'instance.

---

# 5. Déployer la machine

Depuis `terraform/`, initialiser, vérifier et appliquer la configuration :

```bash
terraform init
terraform fmt
terraform validate
terraform plan  -var="admin_cidr=${MY_IP}/32"
terraform apply -var="admin_cidr=${MY_IP}/32"
```

Le fichier `outputs.tf` fourni expose trois informations :

```hcl
output "public_ip" {
  value = aws_instance.web.public_ip
}

output "web_url" {
  value = "http://${aws_instance.web.public_ip}"
}

output "private_key_path" {
  value     = local_sensitive_file.private_key.filename
  sensitive = true
}
```

Afficher les outputs :

```bash
terraform output
```

Le résultat attendu contient `public_ip`, `web_url` et `private_key_path`. Ce dernier est masqué dans l'affichage global car il est déclaré sensible.

À ce stade, la VM existe. Terraform ne garantit pas que cloud-init a terminé son exécution. La présence d'une adresse IP publique ne signifie pas que la machine est prête à être configurée.

---

# 6. Générer l'inventaire Ansible depuis les outputs Terraform

Se placer dans le dossier `ansible/` :

```bash
cd ../ansible
```

Le script `generate_inventory.sh` lit les outputs Terraform. Utiliser le contenu suivant, qui entoure le chemin de la clé de guillemets dans l'inventaire afin de gérer les chemins contenant des espaces :

```bash
#!/usr/bin/env bash
set -euo pipefail

PUBLIC_IP=$(terraform -chdir=../terraform output -raw public_ip)
KEY_PATH=$(terraform -chdir=../terraform output -raw private_key_path)

cat > inventory.ini <<EOF
[web]
${PUBLIC_IP} ansible_user=ec2-user ansible_ssh_private_key_file="${KEY_PATH}" ansible_python_interpreter=/usr/bin/python3
EOF

echo "inventory.ini generated for ${PUBLIC_IP}"
```

Exécuter le script :

```bash
bash generate_inventory.sh
cat inventory.ini
```

L'inventaire contient le groupe `web`, l'adresse publique de l'instance, l'utilisateur `ec2-user`, le chemin de la clé privée et l'interpréteur Python distant. L'option `terraform output -raw` permet de récupérer une valeur texte exploitable par un script, y compris un output marqué sensible. Elle ne doit pas servir à publier des secrets.

```mermaid
flowchart LR
    S["State Terraform"] --> O["Outputs : public_ip et private_key_path"]
    O --> G["generate_inventory.sh"]
    G --> I["inventory.ini : groupe web"]
    I --> A["Ansible"]
    A -->|SSH| E["EC2"]
```

Si l'instance est remplacée ou si son adresse IP change, régénérer l'inventaire avant d'exécuter Ansible.

---

# 7. Tester la connexion Ansible

Installer Ansible dans un environnement Python virtuel afin d'isoler ses dépendances :

```bash
python3 -m venv .venv
source .venv/bin/activate
python3 -m pip install ansible
ansible --version
```

Ne pas versionner le dossier `ansible/.venv/`. Ajouter cette entrée au `.gitignore` si nécessaire.

Ne pas désactiver la vérification des clés d'hôte SSH. Lors de la première connexion à une nouvelle VM, vérifier son empreinte de clé d'hôte par un canal de confiance (par exemple les logs de console EC2 lorsqu'ils affichent les empreintes) avant de l'accepter. Si nécessaire, effectuer une première connexion SSH interactive :

```bash
PUBLIC_IP=$(terraform -chdir=../terraform output -raw public_ip)
KEY_PATH=$(terraform -chdir=../terraform output -raw private_key_path)
ssh -i "$KEY_PATH" "ec2-user@${PUBLIC_IP}"
```

Quitter la session SSH avec `exit` pour revenir au poste local. Si SSH n'est pas encore joignable, patienter jusqu'à ce que l'instance soit accessible et vérifier l'adresse publique et le Security Group.

Depuis le poste, attendre que la connexion soit utilisable, puis que cloud-init termine son exécution :

```bash
ansible -i inventory.ini web -m ansible.builtin.wait_for_connection -a "timeout=300"
ansible -i inventory.ini web -b -m ansible.builtin.command -a "cloud-init status --wait"
ansible -i inventory.ini web -m ping
```

Si la commande cloud-init signale une erreur, consulter `cloud-init status --long` et `/var/log/cloud-init-output.log` sur l'instance avant de poursuivre.

Le résultat attendu du dernier test est `SUCCESS` avec `"ping": "pong"`. Ce module teste la connexion Ansible et le fonctionnement de Python sur la cible, pas le protocole ICMP.

Vérifier également la trace du bootstrap :

```bash
ansible -i inventory.ini web -m ansible.builtin.command -a "cat /etc/mooc-bootstrap.txt"
```

---

# 8. Appliquer la configuration

Le playbook `site.yml` doit attendre que la machine soit joignable et que cloud-init ait terminé, collecter les informations système, installer Nginx, déposer une page HTML puis activer et démarrer le service.

Utiliser la version suivante de `site.yml`. La collecte automatique des informations système est désactivée au début du play pour que les vérifications de disponibilité soient exécutées en premier.

```yaml
---
- name: Configurer le serveur web
  hosts: web
  gather_facts: false
  become: true

  pre_tasks:
    - name: Attendre que la machine soit joignable
      ansible.builtin.wait_for_connection:
        timeout: 300

    - name: Attendre la fin de cloud-init
      ansible.builtin.command: cloud-init status --wait
      changed_when: false

    - name: Collecter les informations système
      ansible.builtin.setup:

  tasks:
    - name: Installer nginx
      ansible.builtin.dnf:
        name: nginx
        state: present

    - name: Déployer la page d'accueil
      ansible.builtin.copy:
        dest: /usr/share/nginx/html/index.html
        mode: '0644'
        content: |
          <!doctype html>
          <html lang="fr">
          <head><meta charset="utf-8"><title>MOOC IaC</title></head>
          <body>
            <h1>Infrastructure provisionnée par Terraform</h1>
            <p>Bootstrap réalisé par cloud-init.</p>
            <p>Configuration applicative réalisée par Ansible.</p>
          </body>
          </html>

    - name: Démarrer nginx
      ansible.builtin.service:
        name: nginx
        state: started
        enabled: true
```

Les modules `dnf`, `copy` et `service` décrivent un état attendu. `become: true` permet d'exécuter les tâches qui nécessitent les droits administrateur.

Vérifier la syntaxe, puis appliquer le playbook :

```bash
ansible-playbook -i inventory.ini site.yml --syntax-check
ansible-playbook -i inventory.ini site.yml
```

Rejouer immédiatement :

```bash
ansible-playbook -i inventory.ini site.yml
```

Sans changement externe, les tâches déjà conformes doivent être signalées `ok` plutôt que `changed`. Le second passage devrait présenter `changed=0` et `failed=0`. La vérification de cloud-init ne modifie pas la machine, ce qui explique `changed_when: false`.

C'est le principe de l'idempotence : rejouer la même configuration ne doit pas provoquer de modifications inutiles lorsque l'état cible est déjà atteint.

---

# 9. Vérifier le résultat

Depuis `ansible/`, récupérer l'IP publique et consulter la page HTTP :

```bash
PUBLIC_IP=$(terraform -chdir=../terraform output -raw public_ip)
curl -fsS "http://${PUBLIC_IP}"
```

On peut également ouvrir cette URL dans le navigateur.

La page doit afficher :

- Infrastructure provisionnée par Terraform
- Bootstrap réalisé par cloud-init
- Configuration applicative réalisée par Ansible

Vérifier le service sur la VM :

```bash
ansible -i inventory.ini web -m ansible.builtin.command -a "systemctl is-active nginx"
```

Le résultat attendu est `active`.

---

# 10. Prendre du recul

Les trois outils ne sont pas interchangeables. Ils interviennent à des niveaux différents de la chaîne d'automatisation.

```mermaid
sequenceDiagram
    participant T as Terraform
    participant E as EC2
    participant C as cloud-init
    participant A as Ansible
    T->>E: Créer réseau et instance avec user_data
    E->>C: Premier démarrage
    C->>E: Préparer Python et le système
    T-->>A: Outputs via inventaire généré
    A->>E: Connexion SSH et attente du bootstrap
    C-->>E: Bootstrap terminé
    A->>E: Installer et configurer Nginx
    E-->>A: État cible atteint
```

| Outil | Responsabilité | Exemple dans la démo |
| --- | --- | --- |
| Terraform | Provisionner les capacités cloud | VPC, réseau, EC2, Security Group |
| cloud-init | Initialiser la machine au premier démarrage | Python 3, fichiers de bootstrap |
| Ansible | Appliquer une configuration système et applicative rejouable | Nginx, page HTML, service activé |

Terraform suit les ressources qu'il gère dans son state. Il ne maintient pas automatiquement le contenu de la page HTML. cloud-init réalise le bootstrap initial, alors qu'Ansible peut être exécuté plusieurs fois pour rétablir l'état applicatif attendu.

Les outputs Terraform constituent le lien entre le provisionnement et la configuration. Ansible n'a pas besoin de connaître les détails de création du VPC pour configurer la VM.

---

# 11. Nettoyage de la démo

Supprimer les ressources AWS créées par Terraform afin d'arrêter leur facturation. Depuis `ansible/`, revenir dans `terraform/` :

```bash
cd ../terraform
MY_IP=$(curl -4 -fsS https://checkip.amazonaws.com)
echo "$MY_IP"
```

Vérifier que l'adresse est non vide, puis afficher le plan de destruction :

```bash
terraform plan -destroy -var="admin_cidr=${MY_IP}/32"
```

Vérifier que le plan cible uniquement les ressources de la démo, puis confirmer leur suppression :

```bash
terraform destroy -var="admin_cidr=${MY_IP}/32"
```

Terraform détruit l'instance EC2, la paire de clés AWS, les règles et le Security Group, la route, son association, la table de routage, l'Internet Gateway, le subnet et le VPC. Il détruit aussi les ressources TLS et Local qu'il gère, dont `demo-key.pem`. Il n'est pas nécessaire de supprimer manuellement les fichiers de travail.

Vérifier que le state ne contient plus de ressources gérées :

```bash
terraform state list
```

Dans la console AWS de la région `eu-west-3`, vérifier que l'instance est terminée, que son volume racine a été supprimé et que les composants réseau et la paire de clés de la démo ont disparu. Une instance terminée peut rester visible quelque temps dans la console.

---

# Ce qu'il faut retenir

- Terraform provisionne les ressources cloud
- cloud-init réalise le bootstrap de la machine au premier démarrage
- Une VM créée n'est pas nécessairement prête à être configurée
- Les outputs Terraform peuvent alimenter dynamiquement un inventaire Ansible
- Ansible applique une configuration système et applicative de façon idempotente
- Une chaîne d'automatisation efficace sépare clairement le provisionnement, le bootstrap et la configuration
