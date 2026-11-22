# Démo 5 — Déployer DEV et PROD à partir du même code

## Objectif de la démo

La démo précédente contient plusieurs valeurs codées en dur. Nous allons maintenant séparer :

```text
CODE COMMUN                PARAMÈTRES
main.tf                    dev.tfvars
variables.tf               prod.tfvars
        \                    /
         \                  /
          même modèle Terraform
```

L'objectif est de montrer qu'un environnement n'est pas un copier-coller du code : c'est **un même modèle avec un jeu de paramètres différent**.

> Pour garder deux states locaux distincts pendant cette démo, nous utiliserons deux workspaces CLI (`dev` et `prod`). Les workspaces ne sont pas le sujet du chapitre ; la gestion du state en équipe sera traitée dans la démo du backend distant.

---

# 1. Remplacer les valeurs codées en dur par des variables

Compléter `variables.tf` avec une validation limitant l'environnement à `dev` ou `prod`.

```hcl
variable "environment" {
  type = string

  validation {
    condition     = ......................................................
    error_message = ......................................................
  }
}
```

Les CIDR et le type d'instance sont également fournis par des variables.

---

# 2. Construire une convention de nommage

Dans `main.tf`, compléter le local :

```hcl
locals {
  name_prefix = ..........................................................
}
```

Les tags utiliseront ce préfixe plutôt que des noms codés en dur.

---

# 3. Paramétrer les ressources

Reprendre la topologie de la démo précédente et remplacer :

```text
10.10.0.0/16      → var.vpc_cidr
10.10.1.0/24      → var.subnet_cidr
t3.micro           → var.instance_type
"demo"             → var.environment
```

---

# 4. Décrire DEV

`dev.tfvars` :

```hcl
environment   = "dev"
vpc_cidr      = "10.20.0.0/16"
subnet_cidr   = "10.20.1.0/24"
instance_type = "t3.micro"
```

Créer ou sélectionner le workspace DEV :

```bash
terraform workspace .....................................................
```

Planifier puis appliquer :

```bash
terraform plan  -var-file=...............................................
terraform apply -var-file=...............................................
```

---

# 5. Décrire PROD

`prod.tfvars` :

```hcl
environment   = "prod"
vpc_cidr      = "10.21.0.0/16"
subnet_cidr   = "10.21.1.0/24"
instance_type = "t3.small"
```

Créer ou sélectionner le workspace PROD, puis appliquer avec le fichier de variables correspondant.

```bash
terraform workspace .....................................................
terraform plan  -var-file=...............................................
terraform apply -var-file=...............................................
```

---

# 6. Comparer les deux environnements

Lister les workspaces :

```bash
terraform workspace list
```

Basculer entre DEV et PROD et afficher les outputs :

```bash
terraform workspace select dev
terraform output

terraform workspace select prod
terraform output
```

Le code `.tf` n'a pas changé : seuls les paramètres et le state de l'environnement diffèrent.

---

# 7. Prendre du recul

Nous avons séparé la **structure** de l'infrastructure de ses **valeurs d'environnement** :

```text
                même code
                   │
          ┌────────┴────────┐
          ▼                 ▼
      dev.tfvars        prod.tfvars
      t3.micro          t3.small
      10.20/16          10.21/16
          │                 │
          ▼                 ▼
         DEV               PROD
```

Cette séparation évite le copier-coller et réduit le risque que deux environnements divergent simplement parce que leur code a évolué séparément.

---

# 8. Nettoyage de la démo

Détruire d'abord PROD :

```bash
terraform workspace select prod
terraform destroy -var-file=prod.tfvars
```

Puis DEV :

```bash
terraform workspace select dev
terraform destroy -var-file=dev.tfvars
```

Revenir au workspace par défaut et supprimer les workspaces de démonstration :

```bash
terraform workspace select default
terraform workspace delete dev
terraform workspace delete prod
```

---

# Ce qu'il faut retenir

- Le code Terraform décrit le modèle commun.
- Les fichiers `.tfvars` portent les différences de paramétrage.
- DEV et PROD peuvent conserver des tailles, CIDR et conventions différentes sans dupliquer la configuration.
- La séparation du state par environnement est indispensable ; nous l'industrialiserons avec un backend distant.
