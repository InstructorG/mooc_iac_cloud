# Démo 7 — Détecter une erreur de configuration et un drift avant la production

## Objectif de la démo

Deux types de problèmes peuvent apparaître : une configuration incorrecte avant le déploiement ou une modification de l'infrastructure réelle après le déploiement.

Nous allons utiliser deux contrôles complémentaires :

```mermaid
flowchart TD
    C["Configuration Terraform"] --> T["terraform test"]
    T --> V["Vérification des règles attendues"]
    C --> P["terraform plan"]
    A["Infrastructure AWS réelle"] --> P
    P --> D["Écarts et changements proposés"]
```

Nous allons d'abord tester les configurations DEV et PROD sans créer de ressources AWS, puis déployer uniquement DEV afin de détecter et corriger une modification réalisée en dehors de Terraform.

## Prérequis

- Terraform installé dans une version compatible avec `versions.tf`
- AWS CLI installé et credentials AWS configurés comme dans la démo 2
- Permissions permettant de créer, consulter, modifier et supprimer les ressources EC2 et VPC de la démo
- Un terminal Bash pour les commandes utilisant des variables shell

Vérifier l'identité AWS :

```bash
aws sts get-caller-identity
```

La configuration Terraform utilise la région `eu-west-3`. Utiliser le même compte AWS pour Terraform et AWS CLI.

> Le déploiement réel de DEV peut générer des coûts AWS. Exécuter le nettoyage à la fin de la démo. Les tests simulés ne créent aucune ressource AWS.

## Organisation du projet

```mermaid
flowchart TD
    R["08_tests_et_drift/"] --> M["main.tf"]
    R --> V["variables.tf"]
    R --> P["versions.tf"]
    R --> O["outputs.tf"]
    R --> D["dev.tfvars"]
    R --> T["tests/"]
    T --> F["infrastructure.tftest.hcl"]
```

La configuration reprend la topologie des démos précédentes : un VPC, un subnet, un Security Group, une règle de trafic sortant et une instance EC2. Le fichier `dev.tfvars` paramètre le déploiement réel. Les paramètres PROD sont définis dans le fichier de test et ne donnent lieu à aucun déploiement réel.

---

## 1. Exécuter les contrôles de base

Depuis le dossier `08_tests_et_drift/` :

```bash
terraform init
terraform fmt -check -recursive
terraform validate
```

- `terraform init` initialise le projet et installe le provider AWS
- `terraform fmt -check -recursive` vérifie le formatage des fichiers sans les modifier
- `terraform validate` vérifie la validité et la cohérence interne de la configuration

Si le contrôle de formatage échoue, exécuter `terraform fmt -recursive` puis relancer le contrôle.

Ces commandes ne prouvent pas que les règles métier sont respectées. Une instance `t3.large` peut par exemple être valide pour Terraform sans correspondre au dimensionnement attendu.

---

## 2. Lire le test Terraform

Le fichier `tests/infrastructure.tftest.hcl` utilise :

```hcl
mock_provider "aws" {}
```

Le provider AWS est simulé uniquement pendant `terraform test`. Il conserve le schéma du provider réel et fournit des valeurs fictives pour les attributs calculés. Aucune ressource AWS n'est créée dans ces tests.

Chaque bloc `run` représente un scénario de test. L'instruction `command = plan` demande à Terraform de calculer un plan dans le contexte du test. Le bloc `variables` fournit les entrées et chaque bloc `assert` vérifie une propriété attendue.

```mermaid
flowchart LR
    V["Variables du scénario"] --> P["Plan Terraform simulé"]
    M["mock_provider aws"] --> P
    P --> A["Assertions"]
    A --> R["Réussite ou échec"]
```

### Tester DEV

Le premier scénario vérifie le type d'instance et le tag `Environment` :

```hcl
mock_provider "aws" {}

run "dev_configuration" {
  command = plan

  variables {
    environment   = "dev"
    vpc_cidr      = "10.40.0.0/16"
    subnet_cidr   = "10.40.1.0/24"
    instance_type = "t3.micro"
  }

  assert {
    condition     = aws_instance.app.instance_type == "t3.micro"
    error_message = "DEV must use t3.micro."
  }

  assert {
    condition     = aws_instance.app.tags["Environment"] == "dev"
    error_message = "DEV instance must be tagged dev."
  }
}
```

### Tester PROD

Le deuxième scénario vérifie une règle de dimensionnement. L'assertion attend une instance `t3.small`.

| Règle | DEV | PROD |
| --- | --- | --- |
| Type d'instance attendu | `t3.micro` | `t3.small` |
| Tag Environment vérifié par une assertion | `dev` | Non testé |
| Déploiement réel pendant la démo | Oui | Non |

Le test ne vérifie que les propriétés couvertes par ses assertions. Il ne valide pas toutes les contraintes AWS, les permissions IAM, les quotas ou la disponibilité des ressources.

---

## 3. Lancer les tests et observer l'erreur volontaire

Le run `prod_configuration` contient déjà la valeur corrigée dans les fichiers de solution. Pour reproduire l'échec initial, remplacer temporairement `instance_type = "t3.small"` par `instance_type = "t3.large"` dans le bloc `variables` de ce run uniquement. Laisser l'assertion inchangée.

```bash
terraform test
```

Résultat attendu pour la configuration contenant l'erreur volontaire (extrait indicatif) :

```text
run "dev_configuration"... pass
run "prod_configuration"... fail

Error: Test assertion failed
PROD must use t3.small.
```

L'assertion PROD compare le type d'instance planifié à la valeur attendue :

```hcl
assert {
  condition     = aws_instance.app.instance_type == "t3.small"
  error_message = "PROD must use t3.small."
}
```

Repérer la valeur incohérente dans le bloc `variables` du run `prod_configuration`, puis corriger ce bloc sans modifier l'assertion.

Le bloc `variables` fournissait `t3.large` alors que l'assertion attend `t3.small`. Le run corrigé est :

```hcl
run "prod_configuration" {
  command = plan

  variables {
    environment   = "prod"
    vpc_cidr      = "10.41.0.0/16"
    subnet_cidr   = "10.41.1.0/24"
    instance_type = "t3.small"
  }

  assert {
    condition     = aws_instance.app.instance_type == "t3.small"
    error_message = "PROD must use t3.small."
  }
}
```

Relancer les tests :

```bash
terraform test
```

Résultat attendu :

```text
run "dev_configuration"... pass
run "prod_configuration"... pass

Success! 2 passed, 0 failed.
```

La correction concerne ici le paramètre fourni par le scénario de test. Elle ne modifie pas une infrastructure PROD existante et ne garantit pas la conformité de futurs déploiements réalisés avec d'autres paramètres.

---

## 4. Déployer réellement DEV

Les tests précédents n'ont créé aucune infrastructure AWS. Les commandes `plan` et `apply` exécutées en dehors de `terraform test` utilisent le provider AWS réel.

Le fichier `dev.tfvars` contient :

```hcl
environment   = "dev"
vpc_cidr      = "10.40.0.0/16"
subnet_cidr   = "10.40.1.0/24"
instance_type = "t3.micro"
```

Déployer DEV :

```bash
terraform plan -var-file=dev.tfvars
terraform apply -var-file=dev.tfvars
```

Examiner le plan avant de confirmer l'application. Sur un projet neuf, le plan doit proposer cinq créations : le VPC, le subnet, le Security Group, sa règle egress et l'instance EC2. La data source AMI effectue une lecture et ne crée pas de ressource.

Récupérer l'identifiant de l'instance :

```bash
terraform output -raw instance_id
```

Cet output est défini dans `outputs.tf` :

```hcl
output "instance_id" {
  value = aws_instance.app.id
}
```

---

## 5. Provoquer un drift hors Terraform

Modifier directement le tag `Environment` de l'instance via AWS CLI :

```bash
INSTANCE_ID=$(terraform output -raw instance_id)

aws ec2 create-tags \
  --region eu-west-3 \
  --resources "$INSTANCE_ID" \
  --tags Key=Environment,Value=manual-change
```

La commande modifie uniquement le tag de l'instance identifiée par l'output Terraform. Le code n'a pas changé :

```hcl
Environment = var.environment
```

avec `environment = "dev"`.

Vérifier la valeur réellement présente dans AWS :

```bash
aws ec2 describe-instances \
  --region eu-west-3 \
  --instance-ids "$INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].Tags[?Key==`Environment`].Value | [0]' \
  --output text
```

Résultat attendu : `manual-change`.

```mermaid
flowchart LR
    C["Code : Environment = dev"] --> A["terraform apply"]
    A --> R["AWS : Environment = dev"]
    R --> M["Modification via AWS CLI"]
    M --> D["AWS : Environment = manual-change"]
    C -. "Écart : drift" .-> D
```

---

## 6. Détecter le drift

Relancer :

```bash
terraform plan -var-file=dev.tfvars
```

Par défaut, Terraform lit l'état des ressources distantes avant de calculer les changements nécessaires pour atteindre l'état désiré.

Le plan doit montrer que le tag contient `manual-change` dans AWS alors que la configuration attend `dev`.

Extrait indicatif du plan :

```text
# aws_instance.app will be updated in-place
~ resource "aws_instance" "app" {
    ~ tags = {
        ~ "Environment" = "manual-change" -> "dev"
      }
  }

Plan: 0 to add, 1 to change, 0 to destroy.
```

Ce résultat suppose qu'aucun autre changement n'est intervenu. Terraform propose une mise à jour sur place, sans remplacer l'instance. Le plan ne modifie pas l'infrastructure AWS.

---

## 7. Réconcilier la réalité avec le code

```bash
terraform apply -var-file=dev.tfvars
```

Après validation du plan affiché, Terraform restaure le tag attendu.

Vérifier la valeur dans AWS :

```bash
aws ec2 describe-instances \
  --region eu-west-3 \
  --instance-ids "$INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].Tags[?Key==`Environment`].Value | [0]' \
  --output text
```

Résultat attendu : `dev`.

Relancer une dernière fois le plan :

```bash
terraform plan -var-file=dev.tfvars
```

Si aucun autre changement n'est intervenu, Terraform ne propose plus de modification :

```text
No changes. Your infrastructure matches the configuration.
```

---

## 8. Prendre du recul

Les contrôles n'interviennent pas tous au même moment :

```mermaid
flowchart TD
    C["Code écrit"] --> F["terraform fmt / validate"]
    F --> T["terraform test : règles attendues"]
    T --> P["terraform plan : changements prévus"]
    P --> A["terraform apply : déploiement"]
    A --> R["Infrastructure réelle"]
    R --> D["terraform plan : détection du drift"]
    D --> Q{"Correction nécessaire ?"}
    Q -->|Oui| B["terraform apply : réconciliation"]
    B --> R
    Q -->|Non| N["Aucun changement"]
```

| Contrôle | Responsabilité | Limite |
| --- | --- | --- |
| `fmt` | Vérifier le formatage | Ne vérifie pas les règles métier |
| `validate` | Vérifier la validité de la configuration | Ne valide pas l'infrastructure réelle |
| `test` avec mock | Vérifier les assertions sans déploiement | Ne prouve pas que le déploiement AWS réussira |
| `plan` | Comparer la configuration à l'état observé et proposer les actions | N'applique pas les changements et ne remplace pas les assertions |
| `apply` | Exécuter les changements validés | Nécessite les accès et les conditions réelles de déploiement |

Un test Terraform ne remplace donc pas le `plan`, et le `plan` ne remplace pas les tests. Ils répondent à des risques différents. La démo illustre la complémentarité de ces contrôles avant et après le déploiement, sans déployer de ressources PROD.

---

## 9. Nettoyage de la démo

Depuis le dossier de la démo, examiner les ressources à détruire :

```bash
terraform plan -destroy -var-file=dev.tfvars
```

Puis supprimer les ressources AWS de DEV :

```bash
terraform destroy -var-file=dev.tfvars
```

Confirmer après avoir vérifié que le plan concerne uniquement les ressources de la démo.

Vérifier que le state ne contient plus de ressources gérées :

```bash
terraform state list
```

Dans la console AWS, région `eu-west-3`, vérifier que :

- L'instance `mooc-test-dev-instance` est terminée (elle peut rester temporairement visible dans la console)
- Le Security Group de la démo et sa règle egress ont été supprimés
- Le subnet `mooc-test-dev-subnet` et le VPC `mooc-test-dev-vpc` ont été supprimés

Aucun nettoyage AWS n'est nécessaire pour PROD puisque ce scénario n'a été exécuté qu'avec le provider simulé.

---

## Ce qu'il faut retenir

- `fmt` vérifie le formatage et `validate` vérifie la validité de la configuration
- `terraform test` permet d'exprimer des assertions sur les propriétés attendues
- Un provider mocké permet de tester une configuration sans déployer de ressources AWS
- Une modification manuelle d'une propriété gérée peut provoquer un drift
- `terraform plan` révèle les changements nécessaires pour revenir à l'état désiré
- `terraform apply` permet de réconcilier l'infrastructure réelle avec le code

## Pour aller plus loin

- [Terraform — Tests et providers simulés](https://developer.hashicorp.com/terraform/language/tests/mocking)
- [Terraform — Commande plan](https://developer.hashicorp.com/terraform/cli/commands/plan)
