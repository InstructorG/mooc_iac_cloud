# Démo 2 — Installer Terraform et connecter le provider AWS

## Objectif de la démo

Dans la démo précédente, nous avons créé une infrastructure directement depuis la console AWS.

Nous allons maintenant préparer l'outil qui nous permettra de déplacer progressivement cette configuration **du clic vers le code**.

À la fin de cette démo, nous aurons :

- installé et vérifié Terraform ;
- vérifié l'accès à notre compte AWS ;
- déclaré le provider AWS dans Terraform ;
- initialisé le projet avec `terraform init` ;
- observé les fichiers créés par Terraform ;
- vérifié que le provider peut communiquer avec AWS.

> Cette démo ne crée encore aucune ressource AWS.

---

## Architecture de la démo

```text
Fichiers Terraform
      │
      ▼
Terraform Core
      │
      │ charge
      ▼
Provider AWS
      │
      │ API AWS
      ▼
Compte AWS
```

Terraform Core ne connaît pas directement les services AWS.

Le **provider AWS** est le plugin qui traduit la configuration Terraform en interactions avec les API AWS.

---

# 1. Vérifier l'installation de Terraform

Terraform est distribué sous forme de CLI.

L'installation dépend du système d'exploitation.

## macOS

```bash
brew tap hashicorp/tap
brew install hashicorp/tap/terraform
```

## Ubuntu / Debian

Suivre la procédure d'installation du dépôt HashiCorp adaptée à votre distribution, puis installer le paquet `terraform`.

## Windows

Installer Terraform avec le gestionnaire de paquets utilisé dans votre environnement ou à partir du binaire officiel HashiCorp.

Une fois l'installation terminée, vérifier la version disponible :

```bash
terraform ...............................................................
```

Résultat attendu :

```text
Terraform v...
```

> La version exacte peut évoluer. Utilisez la version définie pour l'environnement de formation.

---

# 2. Vérifier l'accès à AWS

Terraform ne doit pas contenir directement de clé d'accès AWS dans les fichiers `.tf`.

Le provider AWS sait utiliser les mécanismes d'authentification AWS disponibles dans l'environnement : variables d'environnement, profil AWS, credentials partagés, rôle IAM, etc.

Avant de configurer Terraform, vérifions que notre terminal possède déjà une identité AWS valide :

```bash
aws ...............................................................
```

La commande doit retourner une identité contenant notamment :

```json
{
    "UserId": "...",
    "Account": "...",
    "Arn": "..."
}
```

> Si cette commande échoue, il faut d'abord configurer l'accès AWS fourni pour la formation.

---

# 3. Créer le projet Terraform

Créer un nouveau dossier de travail :

```bash
mkdir demo_02_terraform_provider_aws
cd demo_02_terraform_provider_aws
```

Nous allons commencer avec deux fichiers :

```text
demo_02_terraform_provider_aws/
├── versions.tf
└── main.tf
```

Le fichier `versions.tf` décrira les dépendances de notre projet.

Le fichier `main.tf` contiendra ici la configuration minimale permettant de vérifier l'accès à AWS.

---

# 4. Déclarer le provider AWS

Compléter `versions.tf`.

```hcl
terraform {
  required_version = "........................................"

  required_providers {
    aws = {
      source  = "........................................"
      version = "........................................"
    }
  }
}

provider "aws" {
  region = "........................................"
}
```

### Ce que nous déclarons

Le bloc `required_providers` ne télécharge pas encore le provider.

Il indique à Terraform :

- quel provider est nécessaire ;
- où le trouver ;
- quelles versions sont compatibles avec notre projet.

Le bloc `provider "aws"` configure ensuite son utilisation pour ce projet.

---

# 5. Initialiser le projet

Exécuter :

```bash
terraform ...............................................................
```

Pendant cette étape, observer attentivement la sortie du terminal.

Terraform doit notamment :

```text
- rechercher le provider ...............................................
- télécharger une version compatible ;
- créer le répertoire ..................................................
- créer ou mettre à jour ...............................................
```

À la fin de l'initialisation :

```text
Terraform has been successfully initialized!
```

---

# 6. Observer ce que `terraform init` a créé

Afficher les fichiers du projet, y compris les fichiers cachés.

Exemple sous Linux/macOS :

```bash
ls -la
```

Nous devons maintenant retrouver :

```text
.
├── .terraform/
├── .terraform.lock.hcl
├── main.tf
└── versions.tf
```

## `.terraform/`

Ce répertoire contient notamment les providers téléchargés localement.

Il s'agit d'un artefact de travail local.

## `.terraform.lock.hcl`

Ce fichier enregistre la version exacte du provider sélectionnée par Terraform ainsi que des informations permettant de vérifier le package téléchargé.

Afficher le début du fichier :

```bash
cat ...............................................................
```

Repérer notamment :

```hcl
provider "registry.terraform.io/hashicorp/aws" {
  version     = "..."
  constraints = "..."
  hashes = [
    ...
  ]
}
```

### À retenir

La contrainte dans `versions.tf` indique les versions **acceptables**.

Le lock file enregistre la version **effectivement sélectionnée**.

---

# 7. Vérifier la connexion du provider à AWS

Nous voulons maintenant vérifier que Terraform peut réellement utiliser l'identité AWS disponible dans notre environnement.

Dans `main.tf`, déclarer une lecture de l'identité AWS courante :

```hcl
data "........................................" "current" {
}

output "aws_account_id" {
  value = ...............................................................
}

output "aws_identity_arn" {
  value = ...............................................................
}
```

> Nous approfondirons les `data sources` et les `outputs` plus tard. Ici, ils servent uniquement à vérifier la connexion à AWS sans créer de ressource.

---

# 8. Tester la configuration

Nous utilisons ici `terraform plan` uniquement comme **test de connexion**. Son fonctionnement sera détaillé dans la prochaine démo.

Exécuter :

```bash
terraform ...............................................................
```

Terraform doit pouvoir contacter AWS et afficher les valeurs correspondant à l'identité utilisée.

Exemple :

```text
Changes to Outputs:

  + aws_account_id  = "..."
  + aws_identity_arn = "..."
```

Aucune ressource AWS n'est créée.

---

# 9. Prendre du recul

Nous avons séparé plusieurs responsabilités :

```text
versions.tf
    │
    ├── version de Terraform attendue
    └── dépendance au provider AWS

provider "aws"
    │
    └── configuration du provider

Environnement d'exécution
    │
    └── identité / credentials AWS

terraform init
    │
    ├── téléchargement du provider
    └── génération du lock file
```

Le point important est que **Terraform ne contient pas nos secrets AWS dans le code**.

Le provider récupère l'identité disponible dans l'environnement et s'en sert pour appeler les API AWS.

Nous disposons maintenant de la chaîne minimale :

```text
Code Terraform
      ↓
Terraform Core
      ↓
Provider AWS
      ↓
API AWS
```

La prochaine démo utilisera cette chaîne pour comprendre le cycle `init → plan → apply` et la notion d'état désiré.

---

# 10. Nettoyage de la démo

Cette démo n'a créé aucune ressource AWS.

Le projet peut donc être conservé pour la suite du MOOC.

Si vous souhaitez uniquement réinitialiser le dossier Terraform local, supprimer :

```text
.terraform/
```

Le fichier suivant doit en revanche être conservé avec le projet :

```text
...............................................................
```

Il permettra de conserver la sélection des dépendances du projet de manière reproductible.

---

# Ce qu'il faut retenir

- Terraform Core s'appuie sur des **providers** pour communiquer avec les plateformes externes.
- Le provider AWS est déclaré dans `required_providers`.
- Les credentials AWS ne doivent pas être écrits directement dans les fichiers Terraform.
- `terraform init` télécharge les providers nécessaires au projet.
- `.terraform.lock.hcl` mémorise la version exacte du provider sélectionnée.
- Une fois le provider initialisé et authentifié, Terraform peut interroger les API AWS.
