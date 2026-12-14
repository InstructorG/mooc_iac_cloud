# Démo 8 — Automatiser Terraform avec une pipeline GitHub Actions

## Objectif de la démo

Nous avons jusqu'ici exécuté les contrôles depuis notre poste :

```mermaid
flowchart LR
    F["fmt"] --> V["validate"] --> T["test"] --> P["plan"] --> A["apply"]
```

Nous allons déplacer cette chaîne dans GitHub Actions afin qu'elle s'exécute de manière systématique.

La Pull Request permet de contrôler le code et de relire les changements proposés avant de les intégrer dans `main`. Le déploiement intervient ensuite sur le code intégré.

```mermaid
flowchart TD
    PR["Pull Request vers main"] --> Q["quality : fmt, init, validate, test"]
    Q --> OK{"Contrôles réussis ?"}
    OK -->|Non| E["Corriger le code"]
    OK -->|Oui| P["plan"]
    P --> R["Revue humaine du plan et du code"]
    R --> M["Merge dans main"]
    M --> Q2["quality"]
    Q2 -->|Succès| H["Approbation de déploiement si configurée"]
    H --> A["apply : nouveau plan et application"]
    A --> AWS["Infrastructure DEV sur AWS"]
```

## Prérequis

- Un dépôt GitHub de formation et un compte autorisé à configurer GitHub Actions
- Terraform 1.17.1 et AWS CLI disponibles sur le poste local
- Des credentials AWS valides avec les permissions nécessaires sur les ressources de la démo et sur le backend S3
- Le bucket de backend de la démo 7, recréé avec le projet `bootstrap` s'il a été détruit
- Les fichiers Terraform et les tests fournis avec cette démo

Vérifier l'identité AWS utilisée sur le poste :

```bash
aws sts get-caller-identity
```

> L'instance EC2 peut générer des coûts. Exécuter le nettoyage à la fin de la démo. Utiliser uniquement un compte AWS de formation et des branches GitHub de confiance.

---

# 1. Préparer le dépôt GitHub

Le projet reprend la topologie de la démo précédente : un VPC, un subnet, un Security Group, une règle egress et une instance EC2. Les tests utilisent un provider AWS mocké.

Placer le contenu du dossier `09_github_actions` à la racine d'un dépôt dédié pour que GitHub détecte le workflow et que les commandes Terraform s'exécutent dans le bon répertoire.

```mermaid
flowchart TD
    R["Racine du dépôt"] --> GH[".github/workflows/"]
    GH --> W["terraform.yml"]
    R --> B["backend.tf"]
    R --> M["main.tf"]
    R --> V["variables.tf"]
    R --> VE["versions.tf"]
    R --> O["outputs.tf"]
    R --> D["dev.tfvars"]
    R --> T["tests/"]
    T --> TF["infrastructure.tftest.hcl"]
    R --> G[".gitignore"]
```

Le fichier `backend.tf` fourni contient :

```hcl
terraform {
  backend "s3" {
    key          = "demo09/terraform.tfstate"
    use_lockfile = true
  }
}
```

Le bucket est celui de la démo 7, mais la clé de state est propre à la démo 9. Ne pas utiliser la clé `demo07/terraform.tfstate`.

Le fichier `dev.tfvars` fourni contient :

```hcl
environment   = "dev"
vpc_cidr      = "10.40.0.0/16"
subnet_cidr   = "10.40.1.0/24"
instance_type = "t3.micro"
```

Initialiser les dépendances sans accéder au backend distant et vérifier le projet localement :

```bash
terraform init -backend=false -input=false
terraform fmt -recursive
terraform validate
terraform test
```

Conserver `.terraform.lock.hcl` dans Git pour partager la sélection des versions des providers. Ne pas versionner `.terraform/`, les states locaux, les plans enregistrés ou les credentials.

Pour éviter un déploiement prématuré, créer la branche `main` avec les fichiers Terraform et les tests, sans le workflow de déploiement. Créer ensuite une branche de travail :

```bash
git switch -c demo09-ci-cd
```

Le workflow sera complété sur cette branche et introduit dans `main` via une Pull Request.

---

# 2. Configurer les variables et les secrets du dépôt

Dans **Settings → Secrets and variables → Actions → Variables**, créer les variables de dépôt suivantes :

| Variable | Valeur |
| --- | --- |
| `AWS_REGION` | `eu-west-3` |
| `TF_STATE_BUCKET` | Nom exact du bucket créé dans la démo 7 |

Dans l'onglet **Secrets**, créer les secrets de dépôt suivants :

| Secret | Valeur |
| --- | --- |
| `AWS_ACCESS_KEY_ID` | Access Key ID de formation |
| `AWS_SECRET_ACCESS_KEY` | Secret Access Key de formation |
| `AWS_SESSION_TOKEN` | Session Token si les credentials sont temporaires |

Le Session Token n'est pas nécessaire pour des clés permanentes. Si les credentials sont temporaires, les trois valeurs doivent appartenir à la même session et rester valides pendant l'exécution.

```mermaid
flowchart LR
    V["Variables GitHub : région et bucket"] --> J["Jobs plan et apply"]
    S["Secrets GitHub : credentials AWS"] --> J
    J --> B["Backend S3 : state et lockfile"]
    J --> A["API AWS"]
```

Les valeurs des secrets ne doivent jamais être écrites directement dans les fichiers YAML ou Terraform. Le job `quality` ne reçoit pas de credentials AWS.

> Les secrets de dépôt utilisés pour cet exercice sont accessibles aux workflows autorisés du dépôt. Réserver la démo à un dépôt de confiance avec des permissions AWS limitées. Les secrets ne sont normalement pas transmis aux Pull Requests provenant de forks. Ne pas contourner cette protection avec `pull_request_target`. En entreprise, privilégier OIDC, des credentials temporaires et des rôles distincts pour le plan et le déploiement.

---

# 3. Construire le job `quality`

Le fichier `.github/workflows/terraform.yml` contient un workflow déclenché par une Pull Request vers `main` et par un push sur `main`.

Conserver l'en-tête suivant :

```yaml
name: Terraform CI/CD

on:
  pull_request:
    branches: [main]
  push:
    branches: [main]

permissions:
  contents: read

jobs:
```

Sous la clé `jobs:`, compléter le job `quality` :

```yaml
  quality:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout
        uses: actions/checkout@v7

      - name: Setup Terraform
        uses: hashicorp/setup-terraform@v4
        with:
          terraform_version: '1.17.1'

      - name: Terraform fmt
        run: terraform fmt -check -recursive

      - name: Terraform init without backend
        run: terraform init -backend=false -input=false

      - name: Terraform validate
        run: terraform validate

      - name: Terraform test
        run: terraform test
```

Les commandes attendues sont :

- `terraform fmt -check -recursive` pour vérifier le formatage
- `terraform init -backend=false -input=false` pour installer les dépendances sans initialiser le backend S3
- `terraform validate` pour vérifier la validité de la configuration
- `terraform test` pour exécuter les assertions des tests

Le job utilise les tests fournis dans `tests/infrastructure.tftest.hcl`, avec `mock_provider "aws" {}` et `command = plan`. Il ne crée aucune ressource AWS et ne nécessite pas d'accès au state distant. Cette propriété dépend des tests utilisés : un test sans mock peut nécessiter un accès réel au cloud.

---

# 4. Construire le job `plan`

Le job `plan` doit s'exécuter uniquement sur une Pull Request issue d'une branche du même dépôt, après la réussite de `quality`.

Il doit récupérer le code, installer Terraform, configurer les credentials AWS, initialiser le backend S3 et calculer le plan DEV.

Ajouter ce job sous `jobs:`, au même niveau d'indentation que `quality` :

```yaml
  plan:
    if: github.event_name == 'pull_request' && github.event.pull_request.head.repo.full_name == github.repository
    needs: quality
    runs-on: ubuntu-latest
    steps:
      - name: Checkout
        uses: actions/checkout@v7

      - name: Setup Terraform
        uses: hashicorp/setup-terraform@v4
        with:
          terraform_version: '1.17.1'

      - name: Configure AWS credentials
        uses: aws-actions/configure-aws-credentials@v6
        with:
          aws-access-key-id: ${{ secrets.AWS_ACCESS_KEY_ID }}
          aws-secret-access-key: ${{ secrets.AWS_SECRET_ACCESS_KEY }}
          aws-session-token: ${{ secrets.AWS_SESSION_TOKEN }}
          aws-region: ${{ vars.AWS_REGION }}

      - name: Terraform init
        run: >-
          terraform init -input=false
          -backend-config="bucket=${{ vars.TF_STATE_BUCKET }}"
          -backend-config="region=${{ vars.AWS_REGION }}"

      - name: Terraform plan
        run: terraform plan -input=false -no-color -var-file=dev.tfvars
```

La commande de plan attendue est :

```bash
terraform plan -input=false -no-color -var-file=dev.tfvars
```

`-input=false` évite les demandes interactives sur le runner. `-no-color` facilite la lecture des logs. Le backend et le provider utilisent les credentials configurés par l'action AWS.

Le plan lit le state distant et interroge AWS. Il ne déploie pas l'infrastructure. Il peut aussi acquérir le verrou S3, ce qui nécessite les permissions adaptées sur l'objet `.tflock`.

---

# 5. Construire le job `apply`

Le job `apply` s'exécute après un push sur `main` et après le succès du job `quality` de cette nouvelle exécution.

Ajouter ce dernier job sous `jobs:`, au même niveau que les deux précédents :

```yaml
  apply:
    if: github.event_name == 'push' && github.ref == 'refs/heads/main'
    needs: quality
    environment: production
    concurrency:
      group: demo09-dev-apply
      cancel-in-progress: false
    runs-on: ubuntu-latest
    steps:
      - name: Checkout
        uses: actions/checkout@v7

      - name: Setup Terraform
        uses: hashicorp/setup-terraform@v4
        with:
          terraform_version: '1.17.1'

      - name: Configure AWS credentials
        uses: aws-actions/configure-aws-credentials@v6
        with:
          aws-access-key-id: ${{ secrets.AWS_ACCESS_KEY_ID }}
          aws-secret-access-key: ${{ secrets.AWS_SECRET_ACCESS_KEY }}
          aws-session-token: ${{ secrets.AWS_SESSION_TOKEN }}
          aws-region: ${{ vars.AWS_REGION }}

      - name: Terraform init
        run: >-
          terraform init -input=false
          -backend-config="bucket=${{ vars.TF_STATE_BUCKET }}"
          -backend-config="region=${{ vars.AWS_REGION }}"

      - name: Terraform apply
        run: terraform apply -input=false -auto-approve -var-file=dev.tfvars
```

La commande de déploiement attendue est :

```bash
terraform apply -input=false -auto-approve -var-file=dev.tfvars
```

Les quatre blocs YAML précédents constituent un seul fichier `.github/workflows/terraform.yml`. Ne pas ajouter de deuxième clé `jobs:`.

Le nom de l'environnement GitHub `production` représente ici une étape de protection du déploiement. L'infrastructure réellement créée reste DEV, car la commande utilise `dev.tfvars`.

Dans **Settings → Environments**, créer l'environnement `production`. Restreindre les branches autorisées à `main` et configurer des approbateurs si cette option est disponible pour le dépôt et l'abonnement GitHub. L'approbation ne se produit pas automatiquement du seul fait de déclarer `environment: production`.

Configurer aussi la protection de `main` dans **Settings → Rules → Rulesets** ou **Settings → Branches** selon l'interface disponible : exiger une Pull Request et les contrôles `quality` et `plan` réussis une fois ces contrôles disponibles. Prévoir une revue du code et du plan. Si les protections ne sont pas disponibles, ne merger qu'après avoir effectué manuellement ces vérifications.

`-auto-approve` supprime la confirmation interactive de Terraform. Dans cette démo, la revue avant merge et, si configurée, l'approbation GitHub assurent la validation humaine. Sans ces protections, un push direct sur `main` peut déclencher une application non approuvée.

Le groupe de concurrence limite les jobs `apply` simultanés de cette démo. Le verrou S3 protège aussi le state contre les opérations Terraform concurrentes qui respectent ce verrou, y compris depuis un poste local.

> Le plan de la Pull Request n'est pas enregistré ni transmis au job `apply`. Après le merge, Terraform recalcule un plan sur le code intégré et l'état réel du moment. Le plan exécuté peut donc différer du plan relu. Pour garantir l'application d'un plan précis, il faudrait générer, protéger, approuver puis appliquer un plan enregistré pour le commit concerné.

---

# 6. Déclencher volontairement une erreur

Dans `tests/infrastructure.tftest.hcl`, modifier temporairement l'assertion du run `prod_configuration` :

```hcl
condition = aws_instance.app.instance_type == "t3.large"
```

Le run fournit toujours `instance_type = "t3.small"`. L'assertion est donc volontairement incohérente.

Ajouter les changements à la branche de travail, créer le commit puis pousser la branche :

```bash
git add .github/workflows/terraform.yml tests/infrastructure.tftest.hcl
git commit -m "Add Terraform CI/CD with a failing test"
git push -u origin demo09-ci-cd
```

Créer une Pull Request vers `main`. Dans l'onglet **Actions** ou **Checks**, observer le résultat attendu :

| Job | Résultat attendu |
| --- | --- |
| `quality` | Échec sur `terraform test` |
| `plan` | Non exécuté car `quality` a échoué |
| `apply` | Non exécuté car l'événement est une Pull Request |

Corriger l'assertion en rétablissant la règle initiale :

```hcl
condition = aws_instance.app.instance_type == "t3.small"
```

```bash
git add tests/infrastructure.tftest.hcl
git commit -m "Fix PROD instance size assertion"
git push
```

---

# 7. Observer une pipeline verte

Après correction, observer les résultats de la nouvelle exécution sur la Pull Request :

| Job | Résultat attendu |
| --- | --- |
| `quality` | Succès |
| `plan` | Succès |
| `apply` | Non exécuté |

Relire le plan dans les logs du job `plan` avant de merger. Sur un state vide et dans un compte autorisé, le plan prévoit cinq créations : le VPC, le subnet, le Security Group, sa règle egress et l'instance EC2.

Vérifier que les contrôles requis sont bien configurés, puis intégrer la Pull Request dans `main` après revue.

Une nouvelle exécution est déclenchée par le push résultant du merge :

```mermaid
flowchart TD
    M["Push sur main"] --> Q["quality"]
    Q -->|Succès| H["Protection de l'environnement production si configurée"]
    H --> A["apply avec dev.tfvars"]
    A --> S["State S3 actualisé"]
    A --> I["Infrastructure DEV créée"]
    Q -->|Échec| X["apply non exécuté"]
```

Si une approbation est requise, le job attend la validation dans GitHub Actions. Vérifier ensuite dans la console AWS, région `eu-west-3`, que les ressources attendues existent. Dans S3, vérifier la présence de `demo09/terraform.tfstate`.

---

# 8. Prendre du recul

Le pipeline transforme les bonnes pratiques manuelles en contrôles systématiques.

| Sur le poste | Dans la pipeline |
| --- | --- |
| Penser à formater | Vérification du formatage à chaque exécution |
| Penser à tester | Tests automatiques avant le plan et le déploiement |
| Lancer un plan | Plan à chaque Pull Request de confiance |
| Appliquer manuellement | Application après intégration du code et protections configurées |

```mermaid
flowchart LR
    G["Git : code versionné"] --> C["GitHub Actions : quality gates"]
    C --> P["Plan et revue"]
    P --> A["Apply après intégration"]
    A --> R["AWS : infrastructure réelle"]
    A --> S["S3 : state partagé"]
```

Une pipeline n'améliore pas un mauvais contrôle. Son intérêt vient des **quality gates** qu'elle automatise et des règles qui empêchent de les contourner. Un test mocké valide certaines propriétés du modèle, tandis qu'un plan réel révèle les changements prévus sur AWS. Le backend distant donne au runner et au poste local une référence commune sur les ressources gérées.

---

# 9. Nettoyage de la démo

Attendre la fin des exécutions GitHub Actions et ne pas déclencher de nouveau déploiement pendant le nettoyage. Depuis la racine du projet local, utiliser le code intégré dans `main` et les credentials du même compte AWS que le workflow.

```bash
git switch main
git pull --ff-only
aws sts get-caller-identity
```

Renseigner le nom du bucket S3 utilisé par la pipeline :

```bash
TF_STATE_BUCKET="nom-du-bucket-de-state"

terraform init -input=false \
  -backend-config="bucket=${TF_STATE_BUCKET}" \
  -backend-config="region=eu-west-3"
```

Vérifier le workspace (`default` pour cette démo) et le state avant de détruire :

```bash
terraform workspace show
terraform state list
terraform plan -destroy -var-file=dev.tfvars
terraform destroy -var-file=dev.tfvars
```

Confirmer la destruction. Vérifier que `terraform state list` ne retourne plus de ressources gérées et que l'instance EC2, le Security Group, le subnet et le VPC de DEV ont disparu dans AWS.

Conserver le bucket de backend s'il doit être réutilisé. Sinon, après avoir vérifié que toutes les infrastructures utilisant ce bucket sont détruites et qu'aucune opération n'est en cours, supprimer le backend avec le projet `bootstrap` de la démo 7 :

```bash
# Depuis le répertoire bootstrap/ de la démo 7
terraform destroy
```

Le bucket de bootstrap utilise `force_destroy = true`, ce qui supprime aussi les objets de state et leurs versions. Cette option est réservée au bucket de formation. Ne jamais détruire un backend encore utilisé par une infrastructure.

Après le nettoyage, ne pas merger de nouvelle modification dans `main` tant que le déploiement automatique n'est pas souhaité. Conserver les fichiers du projet pour la suite de la formation.

---

# Ce qu'il faut retenir

- Une pipeline IaC automatise les contrôles et pas seulement `apply`
- Les tests mockés de cette démo peuvent être exécutés sans credentials AWS
- Le plan réel nécessite l'accès au cloud et au state distant
- Le state distant permet au runner GitHub et aux postes de travail de partager une même référence
- Les secrets ne doivent pas être écrits dans le workflow
- Les règles de protection de branche et d'environnement matérialisent les validations humaines lorsqu'elles sont configurées
- Un plan recalculé après merge n'est pas nécessairement identique au plan relu dans la Pull Request
