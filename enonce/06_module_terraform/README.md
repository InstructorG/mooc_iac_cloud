# Démo 6 — Créer et réutiliser un module Terraform

## Objectif de la démo

Dans la démo DEV/PROD, le même modèle était paramétrable, mais toutes les ressources étaient encore définies dans le module racine.

Nous allons maintenant encapsuler cette topologie dans une **brique réutilisable**, puis l'appeler deux fois depuis le module racine.

```mermaid
flowchart TD
    R["Module racine : main.tf"] --> D["module.dev"]
    R --> P["module.prod"]
    D -->|Utilise| M["modules/compute"]
    P -->|Utilise| M
    subgraph T["Topologie définie dans le module"]
        V["VPC"] --> S["Subnet"]
        V --> G["Security Group"]
        S --> E["EC2"]
        G --> E
    end
    M --> T
```

Le module expose des **inputs** et des **outputs**. Le consommateur utilise cette interface sans devoir redéfinir les ressources internes.

> Les deux instances EC2 peuvent générer des coûts tant qu'elles existent. Exécuter la section de nettoyage à la fin de la démo.

## Prérequis

- Terraform et les credentials AWS configurés comme dans la démo 2
- Les permissions nécessaires pour créer et supprimer les ressources AWS de la démo 4
- Les fichiers du projet `06_module_terraform`
- Un projet distinct de la démo précédente, avec son propre state

Vérifier l'identité AWS utilisée :

```bash
aws sts get-caller-identity
```

Dans cette démo, les deux appels du module seront gérés par une même configuration racine et un même state. DEV et PROD désignent ici deux infrastructures de formation dans le même compte AWS. Nous ne réutilisons pas les states de la démo 5.

---

# 1. Créer la structure du module

Le projet contient un module racine et un module enfant dans `modules/compute`.

```mermaid
flowchart TD
    R["06_module_terraform/"] --> A["main.tf"]
    R --> B["versions.tf"]
    R --> C["outputs.tf"]
    R --> M["modules/compute/"]
    M --> D["main.tf"]
    M --> E["variables.tf"]
    M --> F["outputs.tf"]
    M --> G["versions.tf"]
```

| Fichier du module enfant | Rôle |
| --- | --- |
| `main.tf` | Définir les ressources AWS et la data source AMI |
| `variables.tf` | Déclarer les paramètres d'entrée |
| `outputs.tf` | Exposer les informations utiles au consommateur |
| `versions.tf` | Déclarer les dépendances et contraintes de versions |

Le fichier `versions.tf` racine fourni configure le provider AWS dans la région `eu-west-3`. Le fichier `modules/compute/versions.tf` fourni déclare les versions compatibles de Terraform et du provider AWS.

Le module enfant hérite de la configuration par défaut du provider AWS du module racine. Il n'est donc pas nécessaire de déclarer un nouveau bloc `provider "aws"` dans le module enfant.

---

# 2. Définir les inputs

Compléter `modules/compute/variables.tf` avec les cinq variables nécessaires au module.

```hcl
variable "project_name" {
  type = ........................................................
}

variable "environment" {
  type = ........................................................
}

variable "vpc_cidr" {
  type = ........................................................
}

variable "subnet_cidr" {
  type = ........................................................
}

variable "instance_type" {
  type = ........................................................
}
```

Aucune valeur spécifique à DEV ou PROD ne doit être codée en dur à l'intérieur du module. Les valeurs sont fournies par le consommateur lors de chaque appel.

---

# 3. Utiliser les variables dans le module

Reprendre dans `modules/compute/main.tf` la topologie VPC, subnet, Security Group, règle egress et EC2 de la démo précédente.

La data source permet de retrouver une AMI Amazon Linux 2023 x86_64 dans la région configurée :

```hcl
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}
```

Construire un préfixe de nommage à partir du projet et de l'environnement :

```hcl
locals {
  name_prefix = ........................................................
}
```

Compléter les ressources en utilisant les variables pour les paramètres d'environnement et le local pour les conventions de nommage.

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

Les références entre les ressources restent internes au module. Les instances ne disposent pas d'adresse IP publique et aucun accès entrant n'est configuré.

---

# 4. Exposer les outputs utiles

Compléter `modules/compute/outputs.tf` pour exposer l'identifiant de l'instance, son adresse IP privée et l'identifiant du VPC.

```hcl
output "instance_id" {
  value = ........................................................
}

output "private_ip" {
  value = ........................................................
}

output "vpc_id" {
  value = ........................................................
}
```

Ces outputs constituent l'interface de sortie du module. Le module racine pourra y accéder sans référencer directement les ressources internes.

---

# 5. Appeler le module pour DEV

Dans le `main.tf` racine, déclarer un premier appel du module avec les paramètres DEV.

```hcl
module "dev" {
  source = ........................................................

  project_name  = "mooc-iac"
  environment   = "dev"
  vpc_cidr      = "10.30.0.0/16"
  subnet_cidr   = "10.30.1.0/24"
  instance_type = "t3.micro"
}
```

L'argument `source` désigne le chemin du module local. Les autres arguments correspondent aux variables déclarées dans le module enfant.

---

# 6. Réutiliser exactement le même module pour PROD

Ajouter un second appel dans le `main.tf` racine avec les paramètres PROD.

| Paramètre | DEV | PROD |
| --- | --- | --- |
| `project_name` | `mooc-iac` | `mooc-iac` |
| `environment` | `dev` | `prod` |
| `vpc_cidr` | `10.30.0.0/16` | `10.31.0.0/16` |
| `subnet_cidr` | `10.30.1.0/24` | `10.31.1.0/24` |
| `instance_type` | `t3.micro` | `t3.small` |

```hcl
module "prod" {
  source = ........................................................

  project_name  = ........................................................
  environment   = ........................................................
  vpc_cidr      = ........................................................
  subnet_cidr   = ........................................................
  instance_type = ........................................................
}
```

Le code des ressources n'est pas dupliqué. Les deux appels utilisent la même source avec des paramètres différents.

```mermaid
flowchart LR
    M["Module compute : code commun"] --> D["module.dev"]
    M --> P["module.prod"]
    D --> DV["DEV : VPC 10.30.0.0/16, EC2 t3.micro"]
    P --> PV["PROD : VPC 10.31.0.0/16, EC2 t3.small"]
```

---

# 7. Initialiser et observer les modules

Depuis le module racine, initialiser le projet, formater les fichiers et vérifier la configuration :

```bash
terraform init
terraform fmt -recursive
terraform validate
terraform plan
```

Après `terraform init`, observer le fichier `.terraform/modules/modules.json` :

```bash
cat .terraform/modules/modules.json
```

Terraform y enregistre les modules utilisés par le projet. Un module local est utilisé depuis son répertoire source.

Lors d'un premier déploiement avec un state vide, le plan doit annoncer dix créations : cinq ressources AWS pour chaque appel du module. Les data sources AMI lisent des informations existantes et ne créent pas de ressources.

```text
Plan: 10 to add, 0 to change, 0 to destroy.
```

Observer les adresses des ressources dans le plan, par exemple `module.dev.aws_instance.app` et `module.prod.aws_instance.app`. Le préfixe `module.dev` ou `module.prod` distingue les ressources issues de chaque appel.

---

# 8. Appliquer et consommer les outputs

Le fichier `outputs.tf` racine fourni réexpose les identifiants des deux instances :

```hcl
output "dev_instance_id" {
  value = module.dev.instance_id
}

output "prod_instance_id" {
  value = module.prod.instance_id
}
```

Un output du module enfant est accessible au module racine avec la syntaxe `module.<nom_du_module>.<nom_de_l_output>`. Seuls les outputs déclarés dans le module racine sont affichés par `terraform output`.

Appliquer la configuration après avoir vérifié le plan :

```bash
terraform apply
terraform output
terraform state list
```

Vérifier dans la console AWS que les deux infrastructures ont été créées avec leurs propres VPC, subnets, Security Groups et instances EC2. Les tags permettent de distinguer DEV et PROD.

---

# 9. Documenter le module

Si `terraform-docs` est installé, générer la documentation des inputs et outputs :

```bash
terraform-docs markdown table ./modules/compute
```

La commande affiche une documentation Markdown à partir du code du module. Cette étape est facultative pour l'exécution, mais utile pour faciliter sa réutilisation par d'autres équipes.

---

# 10. Prendre du recul

Un module ne sert pas uniquement à raccourcir un fichier. Il crée une **interface réutilisable** autour d'une implémentation d'infrastructure.

```mermaid
flowchart LR
    C["Consommateur : module racine"] -->|Paramètres| I
    subgraph M["Module compute"]
        I["variables.tf : inputs"] --> R["main.tf : ressources AWS"]
        R --> O["outputs.tf : outputs"]
    end
    O -->|Identifiants et IP privée| C
```

Les inputs rendent les différences de paramétrage explicites. Le module centralise les conventions et les ressources communes. Les outputs exposent les informations nécessaires aux autres composants de l'infrastructure.

Le consommateur n'a plus besoin de redéfinir chaque ressource interne pour utiliser la brique. Une évolution du module peut bénéficier à plusieurs environnements, sous réserve de vérifier les impacts du changement avec `terraform plan`.

Dans cette démo, les deux appels du module sont gérés par un seul state racine. Un module ne crée pas automatiquement un state indépendant. Dans un contexte de production, on peut réutiliser le même module depuis plusieurs configurations racines disposant chacune de leur propre state et de leurs propres permissions.

---

# 11. Nettoyage de la démo

Depuis le module racine, afficher le plan de destruction :

```bash
terraform plan -destroy
```

Vérifier que le plan concerne les ressources des deux appels du module, puis les supprimer :

```bash
terraform destroy
```

Dans la console AWS, vérifier que les deux instances EC2 ne sont plus actives et que les VPC, subnets, Security Groups et règles associés ont été supprimés. Une instance terminée peut rester temporairement visible dans la console EC2.

---

# Ce qu'il faut retenir

- Un module encapsule un ensemble cohérent de ressources
- Les variables constituent son interface d'entrée
- Les outputs constituent son interface de sortie
- Le même module peut être instancié plusieurs fois avec des paramètres différents
- La factorisation réduit la duplication et facilite la standardisation
- Un module ne crée pas automatiquement un state indépendant
