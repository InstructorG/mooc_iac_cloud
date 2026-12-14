# Démo 8 — Automatiser les contrôles Terraform avec GitHub Actions

## Objectif de la démo

Nous allons automatiser les contrôles Terraform réalisés précédemment sur notre poste. À chaque modification de cette démo dans GitHub, un runner exécute les commandes de vérification et les tests.

```mermaid
flowchart TD
    C["Commit sur GitHub"] --> R["Runner GitHub Actions"]
    R --> F["terraform fmt"]
    F --> I["terraform init"]
    I --> V["terraform validate"]
    V --> T["terraform test"]
    T --> Q{"Contrôles réussis ?"}
    Q -->|Oui| OK["Pipeline verte"]
    Q -->|Non| KO["Pipeline rouge"]
    KO --> C
```

Cette démo utilise un provider AWS simulé. Elle ne nécessite ni credentials AWS, ni backend distant, ni installation locale de Terraform. Aucune ressource AWS n'est créée par le workflow.

## 1. Préparer son dépôt GitHub

- Créer un fork du dépôt du MOOC dans son propre compte GitHub
- Vérifier que la branche `init` est disponible. Si elle n'est pas la branche par défaut, ne pas limiter le fork à la seule branche par défaut
- Sélectionner la branche `init` dans son fork et créer une branche de travail `demo-ci`
- Ouvrir l'onglet **Actions** et activer les workflows si GitHub le demande

Le workflow se situe à la racine du dépôt, tandis que les fichiers Terraform restent dans le dossier de la démo.

```mermaid
flowchart TD
    R["Racine du dépôt"] --> G[".github/workflows/"]
    G --> W["terraform-ci.yml"]
    R --> E["enonce/"]
    E --> D["08_github_actions/"]
    D --> M["main.tf"]
    D --> V["variables.tf"]
    D --> VE["versions.tf"]
    D --> T["tests/infrastructure.tftest.hcl"]
    D --> RD["README.md"]
```

GitHub ne détecte pas les workflows placés dans un sous-dossier de la démo. Le fichier YAML doit être dans `.github/workflows/` à la racine.

## 2. Comprendre le workflow

Ouvrir `.github/workflows/terraform-ci.yml` depuis la racine du dépôt.

```yaml
name: Terraform CI - Demo 8

on:
  push:
    paths:
      - 'enonce/08_github_actions/**'
      - '.github/workflows/terraform-ci.yml'

permissions:
  contents: read

jobs:
  quality:
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: enonce/08_github_actions
    steps:
      - name: Checkout
        uses: actions/checkout@v6
        with:
          persist-credentials: false

      - name: Setup Terraform
        uses: hashicorp/setup-terraform@v4
        with:
          terraform_version: '1.14.0'

      - name: Format
        run: terraform fmt -check -recursive

      - name: Init
        run: terraform init -input=false

      - name: Validate
        run: terraform validate

      - name: Test
        run: terraform test -no-color
```

| Élément | Rôle |
| --- | --- |
| `on: push` | Déclenche le workflow après un commit poussé sur GitHub |
| `paths` | Limite le déclenchement aux fichiers de la démo et au workflow |
| `runs-on` | Sélectionne une machine GitHub hébergée sous Ubuntu |
| `working-directory` | Exécute les commandes Terraform dans le dossier de la démo |
| `checkout` | Récupère le code du commit |
| `setup-terraform` | Installe Terraform sur le runner |
| `quality` | Exécute les contrôles dans l'ordre |

Le runner utilise sa propre machine temporaire. `terraform init` télécharge le provider, mais le test ne contacte pas les API AWS. Aucun secret GitHub n'est requis.

## 3. Comprendre les tests

Le fichier `tests/infrastructure.tftest.hcl` reprend deux scénarios de configuration.

```hcl
mock_provider "aws" {}
```

Les deux blocs `run` utilisent `command = plan` avec des variables propres à chaque scénario. Les assertions portent sur les propriétés de l'instance EC2.

| Scénario | Propriétés attendues |
| --- | --- |
| DEV | `t3.micro` et tag `Environment = dev` |
| PROD | `t3.small` |

Le provider mocké simule les ressources. Terraform vérifie la configuration sans utiliser les API AWS.

## 4. Déclencher une première exécution

Depuis la branche `demo-ci` de son fork, ouvrir `enonce/08_github_actions/main.tf` dans GitHub et cliquer sur le crayon **Edit this file**.

Ajouter un commentaire HCL en début de fichier :

```hcl
# Démonstration GitHub Actions
```

Enregistrer le commit directement sur `demo-ci`, puis ouvrir l'onglet **Actions**. Sélectionner l'exécution **Terraform CI - Demo 8**, puis le job `quality`.

Résultat attendu : les quatre étapes Terraform réussissent et les deux tests passent. Si le workflow n'apparaît pas, vérifier qu'il est présent à la racine sur la branche utilisée, qu'Actions est activé et que le commit touche le dossier de la démo.

## 5. Provoquer une erreur de configuration

Dans `main.tf`, repérer la ressource `aws_instance.app` :

```hcl
instance_type          = var.instance_type
```

Remplacer uniquement cette ligne par :

```hcl
instance_type          = "t3.large"
```

Conserver l'alignement du code et enregistrer un nouveau commit sur `demo-ci`. Ne pas modifier le fichier de tests.

Dans **Actions**, ouvrir la nouvelle exécution. Le formatage et la validation doivent réussir, mais les assertions sur les tailles d'instance doivent échouer.

## 6. Corriger la configuration

Restaurer la valeur paramétrable dans `main.tf` :

```hcl
instance_type          = var.instance_type
```

Enregistrer un nouveau commit puis ouvrir **Actions**. La pipeline doit redevenir verte.

```mermaid
flowchart LR
    A["Code valide"] --> B["Tests réussis"]
    B --> C["Type d'instance incorrect"]
    C --> D["Tests en échec"]
    D --> E["Correction du code"]
    E --> F["Tests réussis"]
```

La même suite de contrôles est rejouée automatiquement à chaque modification. Aucun lancement manuel de Terraform n'est nécessaire.

## Résultats attendus

Le premier commit réussit. Le deuxième échoue, car `t3.large` ne respecte ni la règle DEV ni la règle PROD. Le dernier commit réussit après restauration de `var.instance_type`. Les tests restent inchangés durant l'exercice.

## 7. Prendre du recul

| Contrôle | Responsabilité |
| --- | --- |
| `terraform fmt -check` | Vérifie le formatage |
| `terraform init` | Prépare les dépendances |
| `terraform validate` | Vérifie la validité de la configuration |
| `terraform test` | Vérifie les propriétés attendues |

Cette pipeline illustre l'intégration continue (CI), pas le déploiement continu (CD). Un test réussi avec un provider mocké ne garantit pas les permissions IAM, les quotas ou la disponibilité des ressources réelles.

Dans une chaîne de déploiement complète, un plan réel et une application contrôlée nécessitent un accès au cloud et un state durable. Ils ne font pas partie de cette démo. Une règle de protection de branche peut rendre un contrôle CI obligatoire avant un merge, mais le workflow seul ne bloque pas les merges.

## Ce qu'il faut retenir

- Un workflow GitHub Actions décrit des opérations exécutées automatiquement
- Le runner installe les outils et exécute les commandes dans le répertoire choisi
- Les tests mockés permettent de contrôler le code sans credentials AWS
- Un contrôle en échec rend visible une erreur avant tout déploiement
- La CI automatise les contrôles, tandis que la CD automatise le déploiement

Aucune ressource AWS n'est créée par cet exercice.