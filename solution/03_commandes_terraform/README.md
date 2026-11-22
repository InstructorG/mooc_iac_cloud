# Démo 3 — Utiliser les commandes Terraform : du code à l'état réel

## Objectif de la démo

Nous isolons le fonctionnement du moteur Terraform avec le provider `local` afin de suivre clairement le cycle `init → plan → apply → state → drift` sans créer de ressource AWS.

---

# 1. Décrire l'état désiré

`main.tf` :

```hcl
resource "local_file" "file_1" {
  filename = "${path.module}/file_1.txt"
  content  = "THIS IS FILE 1"
}

resource "local_file" "file_2" {
  filename = "${path.module}/directory/file_2.txt"
  content  = "THIS IS FILE 2"
}
```

---

# 2. Initialiser le projet

```bash
terraform init
```

---

# 3. Vérifier le code avant de planifier

```bash
terraform fmt
terraform validate
```

---

# 4. Construire le plan d'exécution

```bash
terraform plan -out=tfplan
terraform show tfplan
```

Résultat attendu :

```text
Plan: 2 to add, 0 to change, 0 to destroy.
```

---

# 5. Appliquer exactement le plan validé

```bash
terraform apply tfplan
cat file_1.txt
cat directory/file_2.txt
```

---

# 6. Observer le state Terraform

```bash
terraform state list
terraform state show local_file.file_1
```

---

# 7. Modifier l'état désiré

Modifier :

```hcl
content = "THIS IS FILE 1 - UPDATED"
```

Puis :

```bash
terraform plan
terraform apply
cat file_1.txt
```

Terraform propose une mise à jour de la ressource existante.

---

# 8. Provoquer un drift

```bash
rm file_1.txt
terraform plan
```

Terraform constate que le fichier qu'il suivait dans le state n'existe plus et propose sa recréation.

```bash
terraform apply
cat file_1.txt
```

---

# 9. Prendre du recul

```text
CODE                  STATE                 RÉALITÉ
main.tf               terraform.tfstate     fichiers présents
état désiré           mémoire Terraform     état observé
```

Le `plan` rend l'écart visible avant l'action et l'`apply` exécute la réconciliation.

---

# 10. Nettoyage de la démo

```bash
terraform destroy
rm -f terraform.tfstate terraform.tfstate.backup tfplan
rm -rf directory
```

---

# Ce qu'il faut retenir

- `init` prépare les dépendances.
- `fmt` et `validate` contrôlent le code.
- `plan` calcule le changement.
- `apply` l'exécute.
- le state mémorise les objets gérés.
- le drift apparaît lorsque la réalité s'éloigne du code.
