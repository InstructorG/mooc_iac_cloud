# Démo bonus — Configurer un backend distant et protéger le tfstate

## Objectif de la démo

Jusqu'ici, le state est stocké sur la machine qui exécute Terraform.

```mermaid
flowchart LR
    subgraph A["Poste de travail"]
        C["Configuration Terraform"] --> T["Terraform"]
        T --> S["terraform.tfstate local"]
    end
    T --> AWS["Infrastructure AWS"]
```

Cette approche devient problématique dès que plusieurs personnes ou un pipeline doivent piloter la même infrastructure.

Nous allons :

1. Créer un bucket S3 dédié au state
2. Activer son versioning et son chiffrement
3. Créer une infrastructure avec un state local
4. Migrer ce state vers S3
5. Activer le verrouillage natif S3 avec `use_lockfile = true`
6. Observer le comportement de deux exécutions concurrentes

> Le bucket du backend est créé avec une configuration Terraform séparée appelée `bootstrap`. Le bucket doit exister avant l'initialisation du backend S3.

## Prérequis

- Terraform installé dans une version compatible avec les fichiers `versions.tf` fournis et le verrouillage S3 natif
- AWS CLI installé et credentials AWS configurés comme dans la démo 2
- Permissions permettant de créer, configurer et supprimer les buckets S3 de la démo, leurs objets et leurs versions
- Permissions de lecture et d'écriture sur l'objet de state et de lecture, d'écriture et de suppression sur l'objet de verrouillage
- Deux terminaux pour observer le verrouillage

Vérifier l'identité AWS utilisée :

```bash
aws sts get-caller-identity
```

Les configurations utilisent la région `eu-west-3`. Les commandes shell ci-dessous sont prévues pour Bash (Linux, macOS ou Git Bash).

> Les buckets et les requêtes S3 peuvent générer des coûts. Exécuter le nettoyage à la fin de la démo. Utiliser uniquement des ressources dédiées à cette démo.

## Organisation du projet

```mermaid
flowchart TD
    R["07_backend_distant"] --> B["bootstrap/"]
    R --> I["infrastructure/"]
    B --> B1["main.tf"]
    B --> B2["versions.tf"]
    B --> B3["outputs.tf"]
    I --> I1["main.tf"]
    I --> I2["versions.tf"]
    I --> I3["outputs.tf"]
    I --> I4["backend.tf.example"]
    I --> I5["backend.hcl.example"]
```

Deux configurations Terraform indépendantes sont utilisées :

- `bootstrap/` crée le bucket qui accueillera le state distant et conserve son propre state local
- `infrastructure/` crée un deuxième bucket S3 servant de ressource à gérer et dont le state sera migré

---

## 1. Créer le stockage du backend

Depuis la racine de la démo, se placer dans `bootstrap/` :

```bash
cd bootstrap
```

Le bucket dédié au backend doit avoir un nom unique, conserver les versions du state, chiffrer ses objets et bloquer l'accès public.

### Compléter `bootstrap/main.tf`

```hcl
data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "tfstate" {
  bucket        = ............................................................
  force_destroy = ..............................................

  tags = {
    Name = "mooc-iac-tfstate"
  }
}

resource "aws_s3_bucket_versioning" "tfstate" {
  bucket = .....................................................

  versioning_configuration {
    status = .....................................................
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "tfstate" {
  bucket = .....................................................

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = ..............................................
    }
  }
}

resource "aws_s3_bucket_public_access_block" "tfstate" {
  bucket = .....................................................

  block_public_acls       = ................................
  block_public_policy     = ................................
  ignore_public_acls      = ................................
  restrict_public_buckets = ................................
}
```

Le nom du bucket est construit à partir de l'identifiant du compte AWS. Si ce nom est déjà utilisé, choisir un autre nom unique réservé à cette démo.

Le paramètre `force_destroy = true` permet de supprimer le bucket même s'il contient des objets et leurs versions lors du nettoyage. Il est utilisé ici uniquement pour un environnement de démonstration. Un backend partagé ou de production doit faire l'objet de protections contre la suppression accidentelle.

Le fichier `bootstrap/outputs.tf` expose le nom du bucket :

```hcl
output "backend_bucket_name" {
  value = aws_s3_bucket.tfstate.bucket
}
```

Exécuter :

```bash
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply
```

Vérifier dans le plan la création du bucket et de ses trois ressources de configuration. Après application, récupérer le nom du bucket :

```bash
terraform output -raw backend_bucket_name
```

Conserver ce nom pour la suite. Dans la console S3, vérifier que le versioning est activé, que le chiffrement par défaut est configuré et que l'accès public est bloqué.

---

## 2. Créer volontairement un state local

Depuis `bootstrap/`, se placer dans `infrastructure/` :

```bash
cd ../infrastructure
```

À ce stade, **ne pas encore créer `backend.tf`**. Terraform utilise son backend local par défaut. Cette étape suppose un premier déploiement, sans backend distant déjà configuré dans ce dossier.

Le fichier `infrastructure/main.tf` contient une ressource `random_id` et un bucket S3 de démonstration :

```hcl
resource "random_id" "suffix" {
  byte_length = 4
}

resource "aws_s3_bucket" "demo" {
  bucket        = "mooc-iac-backend-demo-${random_id.suffix.hex}"
  force_destroy = true

  tags = {
    Demo = "remote-state"
  }
}
```

Ce bucket est distinct de celui créé dans `bootstrap/`. Il sert uniquement à observer le cycle de vie du state.

```bash
terraform init
terraform plan
terraform apply
```

Vérifier les ressources et la présence du state local :

```bash
ls -la terraform.tfstate
terraform state list
terraform output
```

Le state local référence `random_id.suffix` et `aws_s3_bucket.demo`. Le fichier `outputs.tf` expose le nom du bucket géré :

```hcl
output "managed_bucket" {
  value = aws_s3_bucket.demo.bucket
}
```

---

## 3. Préparer la configuration du backend S3

Toujours dans `infrastructure/`, copier les fichiers d'exemple :

```bash
cp backend.tf.example backend.tf
cp backend.hcl.example backend.hcl
```

Le fichier `backend.tf` contient la configuration suivante :

```hcl
terraform {
  backend "s3" {
    key          = "demo07/terraform.tfstate"
    use_lockfile = true
  }
}
```

Renseigner dans `backend.hcl` le nom du bucket obtenu à l'étape 1 :

```hcl
bucket = "..............................................................."
region = "eu-west-3"
```

Remplacer les pointillés par la valeur retournée par `terraform output -raw backend_bucket_name` à l'étape 1.

Le backend utilise les credentials AWS disponibles dans l'environnement. Aucun identifiant secret ne doit être écrit dans `backend.tf` ou `backend.hcl`.

La configuration est partielle : le chemin du state et le verrouillage sont décrits dans `backend.tf`, tandis que le nom du bucket et la région sont fournis au moment de l'initialisation.

---

## 4. Migrer le state

Relancer l'initialisation en demandant explicitement la migration du state local vers le nouveau backend :

```bash
terraform init ..........................................................
```

Terraform propose de copier le state existant vers S3. Vérifier la destination puis confirmer la migration avec `yes`.

```mermaid
flowchart LR
    L["State local : terraform.tfstate"] --> M["terraform init -migrate-state"]
    M --> S["Bucket backend S3"]
    S --> O["demo07/terraform.tfstate"]
    M -. "Pas de recréation" .-> R["Bucket AWS déjà géré"]
```

La migration change l'emplacement du state. Elle ne crée pas une nouvelle infrastructure et ne nécessite pas de recréer les ressources déjà gérées.

---

## 5. Vérifier que le state est distant

Toujours dans `infrastructure/`, afficher les ressources suivies et les outputs :

```bash
terraform state list
terraform output
terraform plan
```

Le plan ne doit proposer aucun changement si la configuration et les ressources n'ont pas évolué depuis l'application précédente.

Dans la console AWS, ouvrir le bucket du backend créé dans `bootstrap/` et retrouver l'objet `demo07/terraform.tfstate`. Le versioning permet de conserver les versions successives de cet objet.

Le state peut être consulté avec les commandes Terraform sans télécharger manuellement l'objet S3. Le state peut contenir des informations sensibles et ne doit pas être publié dans Git.

---

## 6. Observer le verrouillage

Dans `infrastructure/main.tf`, modifier le tag du bucket géré :

```hcl
Demo = "remote-state-lock-test"
```

### Terminal A

Depuis `infrastructure/`, exécuter :

```bash
terraform apply
```

Attendre que Terraform affiche le plan de modification et demande la confirmation. Ne pas répondre immédiatement : l'opération détient le verrou du state.

### Terminal B

Ouvrir un second terminal dans le même dossier `infrastructure/`, avec les mêmes credentials AWS. Exécuter :

```bash
terraform plan -lock-timeout=0s
```

La seconde exécution ne peut pas obtenir le verrou déjà détenu par la première. Terraform doit afficher une erreur d'acquisition du verrou, par exemple `Error acquiring the state lock`.

Dans la console S3, observer si possible l'objet `demo07/terraform.tfstate.tflock` pendant que le terminal A attend la confirmation.

```mermaid
sequenceDiagram
    participant A as Terminal A
    participant S as Backend S3
    participant B as Terminal B
    A->>S: Acquisition du verrou
    S-->>A: Verrou obtenu
    Note over A: En attente de confirmation
    B->>S: Tentative d'acquisition du verrou
    S-->>B: Verrou déjà détenu
    Note over B: Le plan est bloqué
    A->>S: Annulation et libération du verrou
    B->>S: Nouvelle tentative
    S-->>B: Verrou disponible
```

Dans le terminal A, répondre `no` au prompt pour annuler l'application sans modifier le bucket. Attendre la fin de la commande et la libération du verrou.

Dans le terminal B, relancer :

```bash
terraform plan
```

Le plan peut à nouveau s'exécuter. Il propose toujours le changement de tag non appliqué. Le fichier `.tflock` est temporaire et n'est pas censé rester présent entre deux opérations normales.

> Ne pas désactiver le verrouillage ni forcer sa suppression pour contourner une opération encore active.

---

## 7. Prendre du recul

### Avant : un state local par poste

```mermaid
flowchart LR
    A["Développeur A"] --> SA["State local A"]
    B["Développeur B"] --> SB["State local B"]
    P["Pipeline CI/CD"] --> N["Aucun state commun"]
```

Des states distincts ne constituent pas une référence commune pour gérer la même infrastructure. Plusieurs exécutions peuvent alors prendre des décisions à partir d'informations différentes.

### Après : un state distant partagé et protégé

```mermaid
flowchart LR
    A["Développeur A"] --> S
    B["Développeur B"] --> S
    P["Pipeline CI/CD"] --> S
    subgraph S3["Bucket backend S3"]
        S["Backend S3"] --> T["terraform.tfstate"]
        S --> L["terraform.tfstate.tflock"]
        T --> V["Versions du state"]
    end
```

Le backend ne remplace pas Git : Git versionne le **code**, alors que le backend conserve l'**état opérationnel** associé à l'infrastructure.

Le verrouillage protège les opérations concurrentes sur un même state lorsque celles-ci utilisent le mécanisme de verrouillage Terraform. Le versioning facilite la récupération après une erreur et le chiffrement protège les données stockées. Ces mécanismes complètent le contrôle des permissions AWS.

---

## 8. Nettoyage de la démo

Toujours supprimer l'infrastructure gérée **avant** de supprimer son backend. Vérifier qu'aucune opération Terraform n'est encore active et que le bucket du backend est exclusivement dédié à cette démo.

### Supprimer l'infrastructure gérée

Dans `infrastructure/`, exécuter :

```bash
terraform plan -destroy
terraform destroy
terraform state list
```

Valider la destruction après vérification du plan. La liste des ressources du state doit être vide. Vérifier dans la console S3 que le bucket de démonstration `mooc-iac-backend-demo-...` a disparu.

### Supprimer le backend

Uniquement après la destruction de l'infrastructure gérée, revenir dans `bootstrap/` :

```bash
cd ../bootstrap
terraform plan -destroy
terraform destroy
```

Le bucket du backend utilise `force_destroy = true` pour permettre la suppression de ses objets et de leurs versions. Cette suppression efface également l'historique du state distant de la démo.

Vérifier dans la console AWS que les deux buckets créés pendant la démo ont bien disparu. Ne jamais supprimer un backend utilisé par une autre infrastructure.

Les fichiers et dossiers locaux du projet sont conservés. Une fois le backend supprimé, la configuration distante ne sera plus utilisable tant qu'un backend valide n'aura pas été préparé et initialisé.

---

## Ce qu'il faut retenir

- Un state partagé fournit une référence commune pour gérer une même infrastructure à plusieurs
- Le backend S3 stocke le state en dehors du poste de travail
- La migration du state n'entraîne pas la recréation des ressources gérées
- Le versioning du bucket facilite la récupération après une erreur
- `use_lockfile = true` protège le state contre les opérations Terraform concurrentes qui respectent le verrouillage
- Les credentials ne doivent pas être codés dans la configuration du backend
- L'infrastructure gérée doit être détruite avant son backend dédié

## Documentation

- [Backend S3](https://developer.hashicorp.com/terraform/language/backend/s3)
- [Commande terraform init](https://developer.hashicorp.com/terraform/cli/commands/init)
- [Verrouillage du state](https://developer.hashicorp.com/terraform/language/state/locking)
