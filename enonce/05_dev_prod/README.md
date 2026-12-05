# Démo 5 — Déployer DEV et PROD à partir du même code

## Objectif de la démo

La démo précédente contient plusieurs valeurs codées en dur. Nous allons maintenant séparer le code commun des paramètres propres à chaque environnement.

```mermaid
flowchart LR
    C["Code commun : main.tf et variables.tf"] --> D["Déploiement DEV"]
    C --> P["Déploiement PROD"]
    VD["dev.tfvars"] --> D
    VP["prod.tfvars"] --> P
```

L'objectif est de montrer qu'un environnement n'est pas un copier-coller du code : c'est **un même modèle avec un jeu de paramètres différent**.

Nous utiliserons deux workspaces CLI (`dev` et `prod`) pour conserver deux states locaux distincts et permettre aux deux infrastructures de coexister. La gestion du state en équipe sera traitée dans la démo du backend distant.

> Les workspaces CLI séparent les states, mais ne constituent pas une isolation des comptes AWS ou des permissions. Dans cette démo, DEV et PROD sont deux environnements de formation dans le même compte AWS.

> Les deux instances EC2 peuvent générer des coûts tant qu'elles existent. Exécuter la section de nettoyage à la fin de la démo.

## Prérequis

- Terraform et le provider AWS configurés comme dans la démo 2
- Les permissions nécessaires pour créer et supprimer les ressources AWS de la démo 4
- Les fichiers du projet `05_dev_prod`, dont `versions.tf`, `variables.tf`, `main.tf`, `outputs.tf`, `dev.tfvars` et `prod.tfvars`
- Un projet distinct de celui de la démo précédente, avec ses propres states

Vérifier l'identité AWS utilisée :

```bash
aws sts get-caller-identity
```

---

# 1. Remplacer les valeurs codées en dur par des variables

Compléter `variables.tf` avec une validation limitant l'environnement à `dev` ou `prod`.

```hcl
variable "aws_region" {
  type    = string
  default = "eu-west-3"
}

variable "environment" {
  type        = string
  description = "Environment name"

  validation {
    condition     = ........................................................
    error_message = ........................................................
  }
}

variable "vpc_cidr" {
  type = string
}

variable "subnet_cidr" {
  type = string
}

variable "instance_type" {
  type = string
}
```

Les CIDR, le type d'instance et la région sont également fournis par des variables. Le fichier `versions.tf` fourni utilise `var.aws_region` pour configurer le provider AWS. La région par défaut est `eu-west-3`.

---

# 2. Construire une convention de nommage

Dans `main.tf`, compléter le bloc `locals` pour construire un préfixe commun à partir de la variable `environment`.

```hcl
locals {
  name_prefix = ........................................................
}
```

Les noms des ressources utiliseront ce préfixe. Les tags permettront également d'identifier l'environnement auquel appartient chaque ressource.

---

# 3. Paramétrer les ressources

Reprendre la topologie de la démo précédente : un VPC, un subnet, un Security Group, une règle egress et une instance EC2. La data source AMI est déjà fournie dans `main.tf`.

Remplacer les valeurs codées en dur par des références aux variables et au local.

| Valeur de la démo précédente | Référence à utiliser |
| --- | --- |
| `10.10.0.0/16` | `var.vpc_cidr` |
| `10.10.1.0/24` | `var.subnet_cidr` |
| `t3.micro` | `var.instance_type` |
| `"demo"` | `var.environment` |
| Noms des ressources | `local.name_prefix` associé au type de ressource |

Compléter les ressources dans `main.tf` :

```hcl
resource "aws_vpc" "main" {
  cidr_block           = ........................................................
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = ........................................................
    Environment = ........................................................
  }
}

resource "aws_subnet" "app" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = ........................................................
  map_public_ip_on_launch = false

  tags = {
    Name        = ........................................................
    Environment = ........................................................
  }
}

resource "aws_security_group" "app" {
  name_prefix = ........................................................
  description = ........................................................
  vpc_id      = aws_vpc.main.id

  tags = {
    Name        = ........................................................
    Environment = ........................................................
  }
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.app.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_instance" "app" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = ........................................................
  subnet_id                   = aws_subnet.app.id
  vpc_security_group_ids      = [aws_security_group.app.id]
  associate_public_ip_address = false

  tags = {
    Name        = ........................................................
    Environment = ........................................................
  }
}
```

Le modèle reste identique pour les deux environnements. Les instances ne disposent pas d'adresse IP publique et aucun accès entrant n'est configuré.

Une fois le code complété, initialiser le projet et vérifier la configuration :

```bash
terraform init
terraform fmt
terraform validate
```

---

# 4. Décrire DEV

Le fichier `dev.tfvars` contient les paramètres de l'environnement DEV :

```hcl
environment   = "dev"
vpc_cidr      = "10.20.0.0/16"
subnet_cidr   = "10.20.1.0/24"
instance_type = "t3.micro"
```

Créer le workspace DEV lors de la première exécution. Si le workspace existe déjà, le sélectionner à la place.

```bash
terraform workspace ........................................................
```

Ou, si le workspace existe déjà :

```bash
terraform workspace ........................................................
```

Planifier puis appliquer la configuration avec le fichier de variables DEV :

```bash
terraform plan -var-file=........................................................
terraform apply -var-file=........................................................
```

Lire le plan avant de confirmer l'application. Lors d'un premier déploiement avec un state vide, Terraform doit prévoir la création des cinq ressources de la topologie.

---

# 5. Décrire PROD

Le fichier `prod.tfvars` contient les paramètres de l'environnement PROD :

```hcl
environment   = "prod"
vpc_cidr      = "10.21.0.0/16"
subnet_cidr   = "10.21.1.0/24"
instance_type = "t3.small"
```

Créer le workspace PROD lors de la première exécution. Si le workspace existe déjà, le sélectionner à la place.

```bash
terraform workspace ........................................................
```

Ou, si le workspace existe déjà :

```bash
terraform workspace ........................................................
```

Planifier puis appliquer avec le fichier de variables PROD :

```bash
terraform plan -var-file=........................................................
terraform apply -var-file=........................................................
```

Le workspace PROD possède son propre state. Terraform ne cherche donc pas à transformer les ressources DEV en ressources PROD. Il crée une deuxième infrastructure si le state PROD est vide.

> Toujours associer le bon fichier `.tfvars` au workspace sélectionné. Terraform ne réalise pas automatiquement cette association.

---

# 6. Comparer les deux environnements

Lister les workspaces :

```bash
terraform workspace list
```

Le fichier `outputs.tf` fourni expose les informations suivantes :

```hcl
output "environment" {
  value = var.environment
}

output "instance_id" {
  value = aws_instance.app.id
}

output "instance_type" {
  value = aws_instance.app.instance_type
}
```

Basculer entre DEV et PROD et afficher les outputs :

```bash
terraform workspace select dev
terraform output

terraform workspace select prod
terraform output
```

Vérifier également dans la console AWS les noms, les tags, les plages CIDR et les types d'instances des deux environnements.

| Paramètre | DEV | PROD |
| --- | --- | --- |
| Environnement | `dev` | `prod` |
| CIDR du VPC | `10.20.0.0/16` | `10.21.0.0/16` |
| CIDR du subnet | `10.20.1.0/24` | `10.21.1.0/24` |
| Type d'instance | `t3.micro` | `t3.small` |
| Préfixe de nommage | `mooc-iac-dev` | `mooc-iac-prod` |
| Workspace | `dev` | `prod` |

Le code `.tf` n'a pas changé : seuls les paramètres, les ressources déployées et le state de chaque environnement diffèrent.

---

# 7. Prendre du recul

Nous avons séparé la **structure** de l'infrastructure de ses **valeurs d'environnement**.

```mermaid
flowchart TD
    C["Même code Terraform"] --> D["Workspace dev + dev.tfvars"]
    C --> P["Workspace prod + prod.tfvars"]
    D --> DV["DEV : t3.micro, VPC 10.20.0.0/16"]
    P --> PV["PROD : t3.small, VPC 10.21.0.0/16"]
    D --> DS["State DEV"]
    P --> PS["State PROD"]
```

Cette séparation évite le copier-coller et réduit le risque que deux environnements divergent simplement parce que leur code a évolué séparément.

Les variables rendent les différences explicites, les locals centralisent les conventions de nommage et les workspaces séparent les états. Les fichiers `.tfvars` peuvent être versionnés lorsqu'ils ne contiennent pas de secrets.

Dans la prochaine démo, nous allons aller plus loin en encapsulant cette topologie dans un module Terraform réutilisable.

---

# 8. Nettoyage de la démo

Les deux environnements ont été créés dans des states distincts. Il faut donc détruire les ressources de chacun en sélectionnant son workspace et son fichier de variables.

Détruire d'abord PROD :

```bash
terraform workspace select prod
terraform plan -destroy -var-file=prod.tfvars
terraform destroy -var-file=prod.tfvars
```

Puis DEV :

```bash
terraform workspace select dev
terraform plan -destroy -var-file=dev.tfvars
terraform destroy -var-file=dev.tfvars
```

Pour chaque destruction, vérifier le plan avant de confirmer.

Dans la console AWS, vérifier que les deux instances EC2 ne sont plus actives et que les VPC, subnets, Security Groups et règles associés à DEV et PROD ont été supprimés. Une instance terminée peut rester temporairement visible dans la console EC2.

Les deux workspaces et les fichiers locaux peuvent être conservés pour rejouer la démonstration.

---

# Ce qu'il faut retenir

- Le code Terraform décrit le modèle commun
- Les fichiers `.tfvars` portent les différences de paramétrage
- Les validations limitent les valeurs acceptées par les variables
- Les locals permettent de centraliser les conventions de nommage
- DEV et PROD peuvent avoir des tailles, des CIDR et des noms différents sans dupliquer la configuration
- Les workspaces CLI permettent de conserver un state distinct par environnement
- La séparation des states sera complétée par un backend distant dans une prochaine démo
