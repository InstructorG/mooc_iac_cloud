# Démo 9 — Automatiser Terraform avec une pipeline GitHub Actions

## Objectif de la démo

Nous avons jusqu'ici exécuté les contrôles depuis notre poste :

```text
fmt → validate → test → plan → apply
```

Nous allons déplacer cette chaîne dans GitHub Actions afin qu'elle s'exécute de manière systématique.

Pipeline cible :

```text
Pull Request
   │
   ├── fmt
   ├── validate
   ├── terraform test
   └── plan
          │
          ▼
       revue humaine
          │
          ▼
      merge main
          │
          ▼
        apply
```

> Cette démo réutilise le backend S3 distant. Le bucket de state doit donc exister avant d'exécuter le workflow.

---

# 1. Préparer le dépôt GitHub

Le projet contient :

```text
.github/workflows/terraform.yml
backend.tf
main.tf
variables.tf
dev.tfvars
tests/
```

Le workflow ne doit jamais contenir directement les credentials AWS.

---

# 2. Configurer les variables du dépôt

Dans **Settings → Secrets and variables → Actions**, créer les variables :

```text
AWS_REGION      = eu-west-3
TF_STATE_BUCKET = <bucket créé dans la démo backend>
```

Créer également les secrets de l'environnement de formation :

```text
AWS_ACCESS_KEY_ID
AWS_SECRET_ACCESS_KEY
```

> Pour un environnement d'entreprise, privilégier une fédération OIDC et des credentials temporaires plutôt que des clés longues durées. Les secrets statiques sont utilisés ici uniquement pour garder la démonstration courte.

---

# 3. Construire le job `quality`

Compléter le workflow afin d'exécuter :

```text
checkout
setup Terraform
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
terraform test
```

Pourquoi `-backend=false` ?

Le job de qualité utilise des tests mockés et n'a pas besoin d'accéder au state distant ni à AWS.

---

# 4. Construire le job `plan`

Le job `plan` ne doit s'exécuter que sur une Pull Request.

Il doit :

1. récupérer le code ;
2. installer Terraform ;
3. injecter les credentials AWS depuis GitHub ;
4. initialiser le backend S3 ;
5. exécuter :

```bash
terraform plan -input=false -no-color -var-file=dev.tfvars
```

Compléter `.github/workflows/terraform.yml`.

---

# 5. Construire le job `apply`

Le job `apply` s'exécute après un push sur `main`.

Il utilise :

```yaml
environment: production
```

Configurer si possible l'environnement GitHub `production` avec une règle d'approbation afin de matérialiser la validation humaine avant l'application.

La commande finale est :

```bash
terraform apply -input=false -auto-approve -var-file=dev.tfvars
```

`-auto-approve` est acceptable ici parce que l'approbation est déplacée au niveau de la pipeline / de l'environnement GitHub.

---

# 6. Déclencher volontairement une erreur

Modifier temporairement une assertion de test ou un fichier Terraform afin de faire échouer `terraform test` ou `terraform validate`.

Créer une Pull Request et observer :

```text
quality ❌
plan    non exécuté
apply   non exécuté
```

Corriger ensuite l'erreur et pousser un nouveau commit.

---

# 7. Observer un pipeline vert

Après correction :

```text
quality ✅
plan    ✅
```

Relire le plan dans les logs avant de merger.

Après merge sur `main`, le job `apply` s'exécute après les éventuelles règles de protection de l'environnement `production`.

---

# 8. Prendre du recul

Le pipeline transforme des bonnes pratiques manuelles en contrôles systématiques :

```text
Sur le poste                  Dans la pipeline
------------                  ----------------
penser à fmt             →    fmt obligatoire
penser à tester          →    test obligatoire
lancer un plan           →    plan à chaque PR
appliquer manuellement   →    apply après validation
```

Le pipeline n'améliore pas un mauvais contrôle : son intérêt vient des **quality gates** qu'il automatise.

---

# 9. Nettoyage de la démo

Depuis un poste disposant des mêmes credentials et du backend distant :

```bash
terraform init \
  -backend-config="bucket=<TF_STATE_BUCKET>" \
  -backend-config="region=eu-west-3"

terraform destroy -var-file=dev.tfvars
```

Conserver le bucket de backend s'il doit être réutilisé dans les démos suivantes. Sinon, le supprimer ensuite avec le projet `bootstrap` de la démo backend.

---

# Ce qu'il faut retenir

- Une pipeline IaC doit automatiser les contrôles, pas seulement `apply`.
- Les tests mockés peuvent être exécutés sans credentials AWS.
- Le `plan` nécessite l'accès au cloud et au state réel.
- Le state distant permet au runner GitHub et aux postes de travail de partager la même référence.
- Les secrets ne doivent pas être écrits dans le workflow.
