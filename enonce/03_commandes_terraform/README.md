# Démo 3 — Utiliser les commandes Terraform : du code à l'état réel

## Objectif de la démo

Nous avons maintenant Terraform et un provider fonctionnel. Avant de créer davantage de ressources cloud, nous allons isoler le fonctionnement du moteur Terraform avec des ressources locales très simples.

L'objectif est de visualiser le cycle suivant :

```mermaid
flowchart TD
    A["Configuration Terraform"] --> B["terraform plan"]
    B --> C["Plan d'exécution"]
    C --> D["terraform apply"]
    D --> E["État réel : fichiers créés"]
    D --> F["State : terraform.tfstate"]
```

Puis nous provoquerons volontairement un **drift** en supprimant une ressource en dehors de Terraform.

> Cette démo utilise le provider `local` afin d'éviter tout coût AWS et de se concentrer sur le comportement de Terraform.

---

# 1. Décrire l'état désiré

Dans `main.tf`, déclarer deux ressources `local_file`.

Le premier fichier doit être créé à la racine du projet :

```hcl
resource "local_file" "file_1" {
  filename = ............................................................
  content  = ............................................................
}
```

Le second doit être créé dans `directory/` :

```hcl
resource "local_file" "file_2" {
  filename = ............................................................
  content  = ............................................................
}
```

Résultat attendu après application :

```mermaid
flowchart TD
    A["Racine du projet"] --> B["file_1.txt"]
    A --> C["directory/"]
    C --> D["file_2.txt"]
    B --- E["THIS IS FILE 1"]
    D --- F["THIS IS FILE 2"]
```

---

# 2. Initialiser le projet

Exécuter la commande d'initialisation :

```bash
terraform ...............................................................
```

Observer le téléchargement du provider `hashicorp/local` et la création de `.terraform.lock.hcl`.

---

# 3. Vérifier le code avant de planifier

Formater le code :

```bash
terraform ...............................................................
```

Puis vérifier sa validité :

```bash
terraform ...............................................................
```

---

# 4. Construire le plan d'exécution

Créer un plan enregistré dans un fichier nommé `tfplan` :

```bash
terraform plan ..........................................................
```

Le résumé doit annoncer deux créations :

```text
Plan: 2 to add, 0 to change, 0 to destroy.
```

Afficher ensuite le plan enregistré :

```bash
terraform show ..........................................................
```

À ce stade, si nous partons d'un environnement sans ressources existantes, aucun des deux fichiers n'a encore été créé.

---

# 5. Appliquer exactement le plan validé

Appliquer le plan :

```bash
terraform apply .........................................................
```

Vérifier les fichiers :

```bash
cat file_1.txt
cat directory/file_2.txt
```

---

# 6. Observer le state Terraform

Lister les ressources connues de Terraform :

```bash
terraform state .........................................................
```

Afficher le détail de la ressource `local_file.file_1` :

```bash
terraform state .........................................................
```

Le fichier `terraform.tfstate` fait le lien entre les adresses logiques du code et les objets réellement gérés.

---

# 7. Modifier l'état désiré

Modifier dans `main.tf` le contenu de `file_1.txt` :

```hcl
content = ".............................................................."
```

Relancer :

```bash
terraform plan
```

Observer que Terraform détecte la modification du contenu. Pour une ressource `local_file`, ce changement entraîne un **remplacement** de la ressource plutôt qu'une mise à jour sur place.

```text
Plan: 1 to add, 0 to change, 1 to destroy.
```

Appliquer la modification :

```bash
terraform apply
```

Puis vérifier le contenu du fichier :

```bash
cat file_1.txt
```

---

# 8. Provoquer un drift

Supprimer manuellement le premier fichier sans modifier le code Terraform :

```bash
rm file_1.txt
```

Le code demande toujours que la ressource existe, mais la réalité a changé.

```mermaid
flowchart TD
    A["Code : file_1.txt doit exister"] --> C["terraform plan"]
    B["Réalité : file_1.txt supprimé"] --> C
    C --> D["Drift détecté : fichier manquant"]
    D --> E["terraform apply"]
    E --> F["Fichier recréé conformément au code"]
```

Relancer :

```bash
terraform plan
```

Observer que Terraform détecte l'écart et propose de recréer la ressource.

Réconcilier l'état réel avec le code :

```bash
terraform apply
```

Vérifier que le fichier existe de nouveau :

```bash
cat file_1.txt
```

---

# 9. Prendre du recul

Cette démo met en évidence trois éléments différents :

```mermaid
flowchart TD
    A["CODE : main.tf<br/>État désiré"] --> D["Terraform plan"]
    B["STATE : terraform.tfstate<br/>Dernier état enregistré"] --> D
    C["RÉALITÉ : fichiers présents<br/>État observé"] -->|Lecture via le provider| D
    D --> E["Actions à réaliser"]
```

Lors de la planification, Terraform s'appuie sur le code, le state et les informations remontées par le provider pour calculer les actions nécessaires.

Le `plan` permet ainsi de visualiser les changements prévus avant de les appliquer.

Deux situations ont été rencontrées dans cette démo :

- Une modification volontaire du code : l'état désiré évolue et Terraform calcule les changements nécessaires
- Une modification réalisée en dehors de Terraform : l'état réel diverge du code et Terraform peut détecter cet écart lors du prochain `plan`

---

# 10. Observer la destruction des ressources

Pour terminer l'exploration du cycle de vie Terraform, nous allons supprimer les deux ressources locales gérées par cette configuration :

```bash
terraform destroy
```

Après validation, vérifier que `file_1.txt` et `directory/file_2.txt` ont été supprimés. Le code Terraform reste disponible pour reproduire les ressources ultérieurement.

Cette démo n'a créé aucune ressource AWS. Aucun nettoyage cloud n'est nécessaire.

---

# Ce qu'il faut retenir

- `terraform init` prépare le projet et ses providers
- `terraform fmt` standardise la mise en forme du code et `terraform validate` vérifie la validité de la configuration
- `terraform plan` calcule les changements sans les appliquer
- `terraform apply` applique les changements prévus pour rapprocher l'état réel de l'état décrit dans le code
- Le state permet à Terraform de suivre les ressources qu'il gère
- Une modification réalisée hors Terraform peut créer un drift que le prochain `plan` peut révéler
- `terraform destroy` supprime les ressources gérées par la configuration
