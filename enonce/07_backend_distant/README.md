# Démo 7 — Configurer un backend distant et protéger le tfstate

## Objectif de la démo

Jusqu'ici, le state est stocké sur la machine qui exécute Terraform :

```text
poste A
 ├── main.tf
 └── terraform.tfstate
```

Cette approche devient problématique dès que plusieurs personnes ou une pipeline doivent piloter la même infrastructure.

Nous allons :

1. créer un bucket S3 dédié au state ;
2. activer son versioning et son chiffrement ;
3. créer volontairement un state local ;
4. migrer ce state vers S3 ;
5. activer le verrouillage natif S3 avec `use_lockfile = true` ;
6. observer le comportement en cas de deux exécutions concurrentes.

> Le bucket de backend est créé avec une configuration Terraform séparée appelée `bootstrap`. Un backend ne peut pas dépendre d'une ressource qui n'existe pas encore.

---

# 1. Créer le stockage du backend

Se placer dans `bootstrap/` et compléter le bucket S3.

Le bucket doit :

- avoir un nom unique ;
- activer le versioning ;
- activer le chiffrement ;
- bloquer l'accès public.

Puis exécuter :

```bash
terraform init
terraform plan
terraform apply
```

Récupérer le nom du bucket :

```bash
terraform output -raw backend_bucket_name
```

---

# 2. Créer volontairement un state local

Se placer dans `infrastructure/`.

À ce stade, **ne pas encore créer `backend.tf`**.

```bash
terraform init
terraform apply
```

Vérifier :

```bash
ls -la
```

Le fichier suivant doit exister localement :

```text
terraform.tfstate
```

---

# 3. Préparer la configuration du backend S3

Copier :

```bash
cp backend.tf.example backend.tf
cp backend.hcl.example backend.hcl
```

Renseigner dans `backend.hcl` le bucket créé par le bootstrap :

```hcl
bucket = "..............................................................."
region = "eu-west-3"
```

Le fichier `backend.tf` contient déjà :

```hcl
terraform {
  backend "s3" {
    key          = "demo07/terraform.tfstate"
    use_lockfile = true
  }
}
```

Les credentials ne sont pas stockés dans ces fichiers.

---

# 4. Migrer le state

Relancer l'initialisation en demandant explicitement une migration :

```bash
terraform init ..........................................................
```

Terraform demande si le state existant doit être copié vers le nouveau backend.

Valider la migration.

---

# 5. Vérifier que le state est distant

Afficher le state via Terraform :

```bash
terraform state list
terraform output
```

Puis observer dans S3 l'objet :

```text
demo07/terraform.tfstate
```

Le versioning du bucket permet également de conserver les versions successives de cet objet.

---

# 6. Observer le verrouillage

Modifier par exemple le tag du bucket géré :

```hcl
Demo = "remote-state-lock-test"
```

Dans un **terminal A**, lancer :

```bash
terraform apply
```

Laisser Terraform attendre la confirmation au prompt.

Pendant que cette opération détient le verrou, lancer dans un **terminal B** :

```bash
terraform plan
```

La seconde exécution ne doit pas pouvoir obtenir simultanément le lock du state.

Annuler ensuite l'opération du terminal A avec `Ctrl+C` si vous ne souhaitez pas appliquer la modification.

---

# 7. Prendre du recul

Avant :

```text
Développeur A → state local A
Développeur B → state local B
Pipeline      → aucun state commun
```

Après :

```text
              ┌───────────────┐
Développeur A ─┤               │
Développeur B ─┤  S3 backend   │ → terraform.tfstate
Pipeline      ─┤  + lockfile   │ → terraform.tfstate.tflock
              └───────────────┘
```

Le backend ne remplace pas Git : Git versionne le **code**, alors que le backend conserve l'**état opérationnel** associé à l'infrastructure.

---

# 8. Nettoyage de la démo

Toujours supprimer l'infrastructure gérée **avant** de supprimer son backend.

Dans `infrastructure/` :

```bash
terraform destroy
```

Puis dans `bootstrap/` :

```bash
terraform destroy
```

Le bucket de bootstrap utilise `force_destroy = true` afin que les objets de state et leurs versions puissent être supprimés pendant cette démo.

Enfin, supprimer les fichiers de configuration locale du backend si nécessaire :

```bash
rm -f infrastructure/backend.tf infrastructure/backend.hcl
```

---

# Ce qu'il faut retenir

- Un state partagé est nécessaire pour travailler à plusieurs sur une même infrastructure.
- Le backend S3 stocke le state en dehors du poste de travail.
- Le versioning du bucket facilite la récupération après une erreur.
- `use_lockfile = true` empêche deux opérations Terraform concurrentes de modifier le même state.
- Les credentials ne doivent pas être codés dans la configuration du backend.
