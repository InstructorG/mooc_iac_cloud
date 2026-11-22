# Démo 6 — Créer et réutiliser un module Terraform

## Objectif de la démo

Dans la démo DEV/PROD, le même modèle était paramétrable, mais toutes les ressources étaient encore définies dans le module racine.

Nous allons maintenant transformer ce modèle en une **brique réutilisable** :

```text
modules/compute
 ├── VPC
 ├── Subnet
 ├── Security Group
 └── EC2

main.tf
 ├── module "dev"
 └── module "prod"
```

Le module expose des **inputs** et des **outputs**, mais masque son implémentation interne.

---

# 1. Créer la structure du module

```text
modules/
└── compute/
    ├── main.tf
    ├── variables.tf
    ├── outputs.tf
    └── versions.tf
```

Déplacer dans le module la topologie VPC / subnet / Security Group / EC2 utilisée précédemment.

---

# 2. Définir les inputs

Compléter `modules/compute/variables.tf` :

```hcl
variable "project_name" {
  type = .................................................................
}

variable "environment" {
  type = .................................................................
}

# vpc_cidr, subnet_cidr, instance_type ...
```

Aucune valeur DEV ou PROD ne doit être codée en dur à l'intérieur du module.

---

# 3. Utiliser les variables dans le module

Construire un préfixe :

```hcl
locals {
  name_prefix = ..........................................................
}
```

Puis remplacer toutes les valeurs spécifiques par `var.*`.

---

# 4. Exposer les outputs utiles

Le module doit exposer au minimum :

```hcl
output "instance_id" {
  value = .................................................................
}

output "private_ip" {
  value = .................................................................
}

output "vpc_id" {
  value = .................................................................
}
```

---

# 5. Appeler le module pour DEV

Dans le `main.tf` racine :

```hcl
module "dev" {
  source = ...............................................................

  project_name  = "mooc-iac"
  environment   = "dev"
  vpc_cidr      = "10.30.0.0/16"
  subnet_cidr   = "10.30.1.0/24"
  instance_type = "t3.micro"
}
```

---

# 6. Réutiliser exactement le même module pour PROD

Ajouter un second appel avec :

```text
environment   = prod
vpc_cidr      = 10.31.0.0/16
subnet_cidr   = 10.31.1.0/24
instance_type = t3.small
```

Le code des ressources n'est pas dupliqué.

---

# 7. Initialiser et observer les modules

```bash
terraform init
terraform validate
terraform plan
```

Après `terraform init`, observer `.terraform/modules/modules.json` : Terraform connaît désormais les modules utilisés par le projet.

---

# 8. Appliquer et consommer les outputs

```bash
terraform apply
terraform output
```

Les outputs du module sont réexposés par le module racine :

```hcl
module.dev.instance_id
module.prod.instance_id
```

---

# 9. Documenter le module

Si `terraform-docs` est disponible, générer la documentation des inputs et outputs :

```bash
terraform-docs markdown table ./modules/compute
```

Cette étape est facultative pour exécuter le module, mais utile pour le rendre consommable par d'autres équipes.

---

# 10. Prendre du recul

Un module ne sert pas uniquement à raccourcir un fichier : il crée une **interface stable** autour d'une implémentation d'infrastructure.

```text
Consommateur             Module
-----------              ----------------
environment  ───────────► variables.tf
vpc_cidr     ───────────►
                          main.tf
instance_id  ◄─────────── outputs.tf
```

Le consommateur n'a plus besoin de connaître toutes les ressources internes pour utiliser la brique.

---

# 11. Nettoyage de la démo

```bash
terraform destroy
```

Terraform supprime les deux instances du module ainsi que leurs VPC, subnets et Security Groups.

---

# Ce qu'il faut retenir

- Un module encapsule un ensemble cohérent de ressources.
- Les variables constituent son interface d'entrée.
- Les outputs constituent son interface de sortie.
- Le même module peut être instancié plusieurs fois avec des paramètres différents.
- La factorisation réduit la duplication et facilite la standardisation.
