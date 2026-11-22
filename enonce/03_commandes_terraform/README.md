# Démo 3 — Utiliser les commandes Terraform : du code à l'état réel

## Objectif de la démo

Nous avons maintenant Terraform et un provider fonctionnel. Avant de créer davantage de ressources cloud, nous allons isoler le fonctionnement du moteur Terraform avec des ressources locales très simples.

L'objectif est de visualiser le cycle :

```text
Configuration Terraform
        ↓
terraform plan
        ↓
plan d'exécution
        ↓
terraform apply
        ↓
état réel + terraform.tfstate
```

Puis nous provoquerons volontairement un **drift** en supprimant une ressource en dehors de Terraform.

> Cette démo utilise le provider `local` afin d'éviter tout coût AWS et de se concentrer sur le comportement de Terraform.

---

# 1. Décrire l'état désiré

Dans `main.tf`, déclarer deux ressources `local_file`.

Le premier fichier doit être créé à la racine :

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

```text
file_1.txt                 → THIS IS FILE 1
directory/file_2.txt       → THIS IS FILE 2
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

Créer un plan enregistré dans un fichier :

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

À ce stade, aucun des deux fichiers n'existe encore.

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

Afficher le détail d'une ressource :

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

Observer que Terraform ne propose plus une création mais une **mise à jour** de la ressource existante.

Appliquer la modification, puis vérifier le contenu du fichier.

---

# 8. Provoquer un drift

Supprimer manuellement le premier fichier sans modifier le code Terraform :

```bash
rm file_1.txt
```

Le code demande toujours que la ressource existe, mais la réalité a changé.

Relancer :

```bash
terraform plan
```

Observer que Terraform détecte l'écart et propose de recréer la ressource.

Réconcilier l'état réel avec le code :

```bash
terraform apply
```

---

# 9. Prendre du recul

Cette démo met en évidence trois éléments différents :

```text
CODE                  STATE                 RÉALITÉ
main.tf               terraform.tfstate     fichiers présents
état désiré           mémoire Terraform     état observé
```

Terraform compare en permanence ces informations pour calculer les actions nécessaires.

Le `plan` n'est donc pas seulement un aperçu esthétique : il matérialise l'écart entre l'état attendu et l'état observé avant toute modification.

---

# 10. Nettoyage de la démo

Supprimer toutes les ressources gérées par cette configuration :

```bash
terraform destroy
```

Après validation, vérifier que `file_1.txt` et `directory/file_2.txt` ont été supprimés.

Le state local peut ensuite être supprimé si la démo ne doit plus être rejouée :

```bash
rm -f terraform.tfstate terraform.tfstate.backup tfplan
rm -rf directory
```

---

# Ce qu'il faut retenir

- `terraform init` prépare le projet et ses providers.
- `terraform fmt` et `terraform validate` contrôlent le code avant son exécution.
- `terraform plan` calcule les changements sans les appliquer.
- `terraform apply` rapproche l'état réel de l'état décrit dans le code.
- Le state permet à Terraform de suivre les ressources qu'il gère.
- Une modification réalisée hors Terraform crée un drift que le prochain `plan` peut révéler.
