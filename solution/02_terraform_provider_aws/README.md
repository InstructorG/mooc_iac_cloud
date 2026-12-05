# Démo 2 — Installer Terraform et connecter le provider AWS

## Objectif de la démo

Dans la démo précédente, nous avons créé une infrastructure directement depuis la console AWS.

Nous allons maintenant préparer l'outil IaC qui nous permettra de déplacer progressivement cette configuration **du clic vers le code**.

À la fin de cette démo, nous aurons :

- installé et vérifié Terraform
- configuré les identifiants AWS sur notre poste de travail
- vérifié l'accès à notre compte AWS
- déclaré le provider AWS dans Terraform
- initialisé le projet avec `terraform init`
- observé les fichiers créés par Terraform
- vérifié que le provider peut communiquer avec AWS

---

## Architecture de la démo

```mermaid
flowchart TD
    A["Fichiers Terraform (.tf)"] --> B["Terraform Core"]
    B -->|Charge| C["Provider AWS"]
    C -->|Appels API AWS| D["Compte AWS"]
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

## Ubuntu / Debian / Windows

Suivre la procédure d'installation HashiCorp adaptée à votre système d'exploitation.

Lien : [Installer Terraform](https://developer.hashicorp.com/terraform/install)

Une fois l'installation terminée, vérifier la version disponible :

```bash
terraform version
```

Résultat attendu :

```text
Terraform v...
```

---

# 2. Configurer et vérifier l'accès à AWS

Terraform ne doit pas contenir de clés d'accès AWS directement dans les fichiers `.tf`.

Le provider AWS sait utiliser les mécanismes d'authentification disponibles dans l'environnement : variables d'environnement, profils AWS, fichiers de configuration partagés ou rôles IAM.

## 2.1. Installer et vérifier l'AWS CLI

Installer l'AWS CLI v2 en suivant la procédure adaptée à votre système d'exploitation :

[Installer l'AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)

Vérifier l'installation :

```bash
aws --version
```

## 2.2. Configurer les identifiants AWS en local

Pour cette formation, nous allons utiliser les clés d'accès AWS fournies pour configurer un profil local. Les identifiants temporaires sont à privilégier.

Créer le profil `mooc-iac` :

```bash
aws configure --profile mooc-iac
```

La CLI demande les informations suivantes :

```text
AWS Access Key ID [None]: <identifiant fourni>
AWS Secret Access Key [None]: <clé secrète fournie>
Default region name [None]: eu-west-3
Default output format [None]: json
```

La région `eu-west-3` (Paris) est un exemple à adapter à l'environnement de formation.

Si les clés fournies sont temporaires et accompagnées d'un `AWS_SESSION_TOKEN`, renseigner également ce jeton dans le profil `mooc-iac` du fichier local `~/.aws/credentials` (ou `%USERPROFILE%\.aws\credentials` sous Windows) avec la propriété `aws_session_token`. Les trois valeurs doivent appartenir à la même session et être renouvelées à expiration.

Ne jamais afficher de véritables secrets ou enregistrer dans Git.

### Sélectionner le profil pour AWS CLI et Terraform

Sous Linux et macOS :

```bash
export AWS_PROFILE=mooc-iac
```

Sous Windows (PowerShell) :

```powershell
$env:AWS_PROFILE = "mooc-iac"
```

Cette variable sélectionne le profil pour les commandes exécutées dans le terminal courant. Si d'anciennes variables `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` ou `AWS_SESSION_TOKEN` sont présentes, les retirer de ce terminal afin d'éviter qu'elles prennent le dessus sur les identifiants du profil.

## 2.3. Observer la configuration locale

Sous Linux et macOS, les fichiers de configuration AWS sont stockés dans `~/.aws/`. Sous Windows, ils se trouvent par défaut dans `%USERPROFILE%\.aws\`.

```mermaid
flowchart TD
    A["Configuration AWS locale (.aws)"] --> B["config"]
    A --> C["credentials"]
    B --> D["Profils, région et format de sortie"]
    C --> E["Clés d'accès et jeton éventuel"]
    F["AWS_PROFILE=mooc-iac"] --> G["AWS CLI"]
    F --> H["Provider AWS Terraform"]
    G --> I["API AWS"]
    H --> I
```

Ces fichiers restent en dehors du projet Terraform.

## 2.4. Vérifier l'identité AWS utilisée

Avant de configurer Terraform, vérifions que notre terminal possède une identité AWS valide :

```bash
aws sts get-caller-identity
```

La commande retourne une identité contenant les informations suivantes :

```json
{
    "UserId": "...",
    "Account": "...",
    "Arn": "..."
}
```

Vérifier que le compte et l'identité correspondent à l'environnement prévu pour la formation.

> Si cette commande échoue, vérifier le profil sélectionné et la validité des identifiants avant de poursuivre. Si les identifiants temporaires ont expiré, les renouveler.

Documentation : [Authentification AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/cli-chap-authentication.html) et [Configuration du provider AWS](https://registry.terraform.io/providers/hashicorp/aws/latest/docs).

---

# 3. Créer le projet Terraform

Se placer dans le dossier de la démo :

```bash
cd demo_02_terraform_provider_aws
```

Nous allons commencer avec deux fichiers :

```mermaid
flowchart TD
    A["demo_02_terraform_provider_aws/"] --> B["versions.tf"]
    A --> C["main.tf"]
```

Le fichier `versions.tf` décrira les dépendances de notre projet.

Le fichier `main.tf` contiendra ici la configuration minimale permettant de vérifier l'accès à AWS.

---

# 4. Déclarer le provider AWS

Voici le contenu complet de `versions.tf`.

```hcl
terraform {
  required_version = "~> 1.17.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "eu-west-3"
}
```

> `eu-west-3` est la région utilisée pour cet exemple. Adaptez-la à votre environnement de formation.

### Ce que nous déclarons

Le bloc `required_providers` ne télécharge pas encore le provider.

Il indique à Terraform :

- quel provider est nécessaire
- où le trouver
- quelles versions sont compatibles avec notre projet

Le bloc `provider "aws"` configure ensuite son utilisation pour ce projet.

La contrainte `~> 1.17.0` accepte les versions Terraform 1.17.x. La contrainte `~> 6.0` accepte les versions 6.x du provider AWS. Le lock file enregistre la version exacte du provider sélectionnée.

L'authentification reste externe au code Terraform : le provider utilisera le profil AWS sélectionné dans le terminal.

---

# 5. Initialiser le projet

Exécuter :

```bash
terraform init
```

Pendant cette étape, observer attentivement la sortie du terminal.

Terraform va :

- rechercher le provider AWS (`hashicorp/aws`)
- télécharger une version compatible
- créer le répertoire `.terraform/`
- créer ou mettre à jour `.terraform.lock.hcl`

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

```mermaid
flowchart TD
    A["Dossier du projet"] --> B[".terraform/"]
    A --> C[".terraform.lock.hcl"]
    A --> D["main.tf"]
    A --> E["versions.tf"]
```

## `.terraform/`

Ce répertoire contient les providers téléchargés localement.

Il s'agit d'un artefact de travail local qui ne doit pas être versionné dans Git.

## `.terraform.lock.hcl`

Ce fichier enregistre la version exacte du provider sélectionnée par Terraform ainsi que les empreintes permettant de vérifier le package téléchargé.

Afficher le contenu du fichier :

```bash
cat .terraform.lock.hcl
```

Repérer les trois éléments suivants :

```hcl
provider "registry.terraform.io/hashicorp/aws" {
  version     = "..."
  constraints = "~> 6.0"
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
data "aws_caller_identity" "current" {
}

output "aws_account_id" {
  value = data.aws_caller_identity.current.account_id
}

output "aws_identity_arn" {
  value = data.aws_caller_identity.current.arn
}
```

> Nous approfondirons les `data sources` et les `outputs` plus tard. Ici, ils servent uniquement à vérifier la connexion à AWS sans créer de ressource.

---

# 8. Tester la configuration

Nous utilisons ici `terraform plan` uniquement comme **test de connexion**. Son fonctionnement sera détaillé dans la prochaine démo.

Exécuter :

```bash
terraform plan
```

Terraform doit pouvoir contacter AWS et afficher les valeurs correspondant à l'identité utilisée.

Exemple :

```text
Changes to Outputs:

  + aws_account_id   = "123456789012"
  + aws_identity_arn = "arn:aws:iam::123456789012:..."
```

Les valeurs affichées dépendent du compte et de l’identité utilisés.

Aucune ressource AWS n'est créée. Cette vérification confirme que le provider peut interroger AWS avec l'identité sélectionnée, sans pour autant garantir toutes les permissions nécessaires aux prochaines démos.

---

# 9. Prendre du recul

Nous avons séparé plusieurs responsabilités :

```mermaid
flowchart LR
    A["versions.tf"] --> A1["Version de Terraform attendue"]
    A --> A2["Dépendance au provider AWS"]
    B["Bloc provider AWS"] --> B1["Configuration du provider"]
    C["Environnement d'exécution"] --> C1["Identité et identifiants AWS"]
    D["terraform init"] --> D1["Téléchargement du provider"]
    D --> D2["Génération ou mise à jour du lock file"]
```

Le point important est que **nos secrets AWS ne sont pas stockés dans le code Terraform**.

Le provider récupère l'identité disponible dans l'environnement et s'en sert pour appeler les API AWS.

Nous disposons maintenant de la chaîne minimale :

```mermaid
flowchart LR
    A["Code Terraform"] --> B["Terraform Core"]
    B --> C["Provider AWS"]
    C --> D["API AWS"]
    E["Profil AWS local"] --> C
```

La prochaine démo utilisera cette chaîne pour comprendre le cycle `init → plan → apply` et la notion d'état désiré.

---

# 10. Nettoyage de la démo

Cette démo n'a créé aucune ressource AWS. Il n'est donc pas nécessaire d'exécuter `terraform destroy`.

Le projet peut être conservé pour la suite du MOOC.

Si vous souhaitez réinitialiser uniquement les dépendances Terraform téléchargées localement, supprimer le répertoire `.terraform/` depuis le dossier de la démo.

Sous Linux et macOS :

```bash
rm -rf .terraform/
```

Sous Windows (PowerShell) :

```powershell
Remove-Item -Recurse -Force .terraform
```

Conserver le fichier `.terraform.lock.hcl` et le versionner dans Git afin de conserver la sélection des dépendances du projet. Les fichiers `versions.tf` et `main.tf` sont également conservés.

Pour télécharger à nouveau les dépendances, il suffira d'exécuter :

```bash
terraform init
```

Le profil AWS `mooc-iac` peut être conservé pour les prochaines démos.

---

# Ce qu'il faut retenir

- Terraform Core s'appuie sur des **providers** pour communiquer avec les plateformes externes
- Le provider AWS est déclaré dans `required_providers`
- Les identifiants AWS sont configurés en dehors du code Terraform et les identifiants temporaires sont à privilégier
- `terraform init` télécharge les providers nécessaires au projet
- `.terraform.lock.hcl` mémorise la version exacte du provider sélectionnée et doit être versionné dans Git
- Une fois le provider initialisé et authentifié, Terraform peut interroger les API AWS
