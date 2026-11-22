# Démo 7 — Configurer un backend distant et protéger le tfstate — Solution

# 1. Bootstrap

Utiliser `bootstrap/main.tf`, puis :

```bash
cd bootstrap
terraform init
terraform apply
BACKEND_BUCKET=$(terraform output -raw backend_bucket_name)
echo "$BACKEND_BUCKET"
```

# 2. Créer le state local

```bash
cd ../infrastructure
terraform init
terraform apply
ls -la terraform.tfstate
```

# 3. Ajouter le backend

```bash
cp backend.tf.example backend.tf
cat > backend.hcl <<EOF
bucket = "${BACKEND_BUCKET}"
region = "eu-west-3"
EOF
```

# 4. Migrer

```bash
terraform init -migrate-state -backend-config=backend.hcl
```

Valider la copie du state lorsque Terraform la propose.

# 5. Vérifier

```bash
terraform state list
terraform output
```

Le state se trouve désormais dans :

```text
s3://<backend-bucket>/demo07/terraform.tfstate
```

# 6. Verrouillage

Modifier temporairement le tag `Demo` dans `infrastructure/main.tf`, puis :

Terminal A :

```bash
terraform apply
```

Laisser le prompt ouvert.

Terminal B :

```bash
terraform plan
```

La seconde commande doit échouer ou attendre car le state est verrouillé.

# 7. Nettoyage

```bash
# infrastructure/
terraform destroy

# bootstrap/
cd ../bootstrap
terraform destroy

cd ..
rm -f infrastructure/backend.tf infrastructure/backend.hcl
```
