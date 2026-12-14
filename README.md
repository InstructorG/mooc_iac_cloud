# Démos du MOOC — Infrastructure as Code et automatisation cloud

Ce dépôt regroupe neuf démonstrations pratiques et une démonstration bonus du MOOC. Elles permettent de passer progressivement du déploiement manuel de ressources AWS à une chaîne complète de provisionnement et de configuration automatisés.

## Progression

Les démonstrations sont à réaliser dans l’ordre proposé. Chaque lien ouvre le dossier de l’énoncé correspondant.

### [Démo 1 — Déployer une infrastructure AWS manuellement : où apparaissent les limites ?](./enonce/01_aws_manuel/)

Créer des ressources depuis la console AWS et identifier les limites des opérations manuelles.

### [Démo 2 — Installer Terraform et connecter le provider AWS](./enonce/02_terraform_provider_aws/)

Installer Terraform, configurer les credentials AWS et initialiser le provider.

### [Démo 3 — Utiliser les commandes Terraform : du code à l'état réel](./enonce/03_commandes_terraform/)

Comprendre le cycle `init`, `plan`, `apply`, le state et la détection du drift.

### [Démo 4 — Créer sa première infrastructure AWS avec Terraform](./enonce/04_premiere_infra_aws/)

Déployer un VPC, un subnet, un Security Group et une instance EC2 en utilisant les références Terraform.

### [Démo 5 — Déployer DEV et PROD à partir du même code](./enonce/05_dev_prod/)

Paramétrer une configuration commune avec des variables et des fichiers `.tfvars`, tout en séparant les states.

### [Démo 6 — Créer et réutiliser un module Terraform](./enonce/06_module_terraform/)

Encapsuler des ressources dans un module réutilisable avec des inputs et des outputs.

### [Démo 7 — Détecter une erreur de configuration et un drift avant la production](./enonce/07_tests_et_drift/)

Vérifier les propriétés attendues avec des tests mockés et détecter une modification manuelle sur AWS.

### [Démo 8 — Automatiser Terraform avec une pipeline GitHub Actions](./enonce/08_github_actions/)

Automatiser les contrôles, la planification et le déploiement avec une pipeline CI/CD.

### [Démo 9 — Déployer puis configurer automatiquement une machine cloud](./enonce/09_machine_cloud/)

Provisionner une VM avec Terraform, l’initialiser avec cloud-init et configurer Nginx avec Ansible.

### [Démo bonus — Configurer un backend distant et protéger le tfstate](./enonce/bonus_backend_distant/)

Migrer le state vers S3 et mettre en place le versioning, le chiffrement et le verrouillage.

## Organisation des supports

- `enonce/` : supports des démonstrations et fichiers à compléter
- `solution/` : corrigés des démonstrations, organisés selon la même progression

Chaque démonstration dispose de son propre `README.md`, qui présente les objectifs, les étapes de réalisation, les commandes à exécuter et les résultats attendus.

Les parties techniques à compléter sont signalées par des `TODO` ou des pointillés. Les explications, les prises de recul et les conclusions sont disponibles intégralement dans les énoncés.

## Prérequis

- Un compte AWS et les permissions nécessaires aux démonstrations
- Un terminal et un éditeur de code
- Git et un compte GitHub pour la démonstration CI/CD

L’installation de Terraform et la configuration de l’accès à AWS sont abordées au début du parcours. Les outils complémentaires sont présentés dans les démonstrations qui les utilisent.

## Bonnes pratiques

- Lire le plan Terraform avant d’appliquer des changements
- Ne jamais versionner les credentials AWS, les clés privées ou les fichiers de state locaux
- Réaliser les démonstrations dans un environnement AWS dédié à l’apprentissage
- Suivre les étapes de nettoyage à la fin de chaque démonstration qui crée des ressources AWS afin d’éviter des coûts inutiles
- Conserver le code et les fichiers de travail pour pouvoir rejouer les démonstrations

> **Attention aux coûts AWS :** certaines ressources utilisées dans les démonstrations peuvent être facturées. Vérifier leur suppression dans AWS après le nettoyage. Lorsqu’un backend distant est nécessaire à une autre démonstration, le conserver jusqu’à la fin de son utilisation.
