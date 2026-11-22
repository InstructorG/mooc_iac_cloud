# Démo 8 — Détecter une erreur de configuration et un drift avant la production

## Objectif de la démo

Deux types de problèmes peuvent apparaître :

```text
1. Le code ou ses paramètres sont incorrects AVANT le déploiement.
2. L'infrastructure réelle a été modifiée APRÈS le déploiement.
```

Nous allons utiliser deux contrôles complémentaires :

```text
terraform test  → vérifier des propriétés attendues de la configuration
terraform plan  → révéler l'écart entre le code et l'infrastructure réelle
```

---

# 1. Exécuter les contrôles de base

```bash
terraform init
terraform fmt -check -recursive
terraform validate
```

Ces commandes vérifient la forme et la cohérence de la configuration, mais elles ne prouvent pas que nos règles métier sont respectées.

---

# 2. Lire le test Terraform

Le fichier `tests/infrastructure.tftest.hcl` utilise :

```hcl
mock_provider "aws" {}
```

Le provider AWS est simulé pendant ces tests : aucune ressource AWS n'est créée.

Le premier test vérifie notamment :

```text
DEV → t3.micro
DEV → tag Environment=dev
```

Le second vérifie une règle de dimensionnement :

```text
PROD → t3.small
```

---

# 3. Lancer les tests et observer l'erreur volontaire

```bash
terraform test
```

Le run `prod_configuration` doit échouer.

Repérer dans le test la valeur incohérente :

```hcl
instance_type = ..........................................................
```

Corriger cette valeur afin qu'elle respecte l'assertion puis relancer :

```bash
terraform test
```

Les deux tests doivent être verts.

---

# 4. Déployer réellement DEV

Les tests précédents n'ont créé aucune infrastructure.

Déployer maintenant DEV :

```bash
terraform plan  -var-file=dev.tfvars
terraform apply -var-file=dev.tfvars
```

Récupérer l'identifiant de l'instance :

```bash
terraform output -raw instance_id
```

---

# 5. Provoquer un drift hors Terraform

Modifier directement le tag `Environment` de l'instance via AWS CLI :

```bash
INSTANCE_ID=$(terraform output -raw instance_id)

aws ec2 create-tags \
  --resources "$INSTANCE_ID" \
  --tags Key=Environment,Value=manual-change
```

Le code demande toujours :

```hcl
Environment = var.environment
```

avec `environment = "dev"`.

---

# 6. Détecter le drift

Relancer :

```bash
terraform plan -var-file=dev.tfvars
```

Le plan doit montrer que l'infrastructure réelle contient `manual-change` alors que la configuration attend `dev`.

Aucune correction n'est encore appliquée tant que le plan n'est pas validé.

---

# 7. Réconcilier la réalité avec le code

```bash
terraform apply -var-file=dev.tfvars
```

Terraform restaure le tag attendu.

---

# 8. Prendre du recul

Les contrôles n'interviennent pas tous au même moment :

```text
Code écrit
   │
   ├── fmt / validate
   │
   ├── terraform test       → règles attendues
   │
   ▼
Déploiement
   │
   ▼
Infrastructure réelle
   │
   └── terraform plan       → drift / changement proposé
```

Un test Terraform ne remplace donc pas le `plan`, et le `plan` ne remplace pas les tests. Ils répondent à des risques différents.

---

# 9. Nettoyage de la démo

```bash
terraform destroy -var-file=dev.tfvars
```

La commande supprime l'instance, le Security Group, le subnet et le VPC créés pour DEV.

---

# Ce qu'il faut retenir

- `fmt` et `validate` contrôlent la syntaxe et la validité de la configuration.
- `terraform test` permet d'exprimer des assertions sur le comportement attendu.
- Un provider mocké permet de tester une configuration sans appeler réellement AWS.
- Un changement manuel dans AWS provoque un drift.
- `terraform plan` révèle ce drift avant de réappliquer l'état désiré.
