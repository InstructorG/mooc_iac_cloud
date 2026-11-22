# Démo 10 — Terraform + cloud-init + Ansible — Solution

Utiliser `terraform/main.tf` comme configuration complète.

# Déploiement

```bash
cd terraform
MY_IP=$(curl -s https://checkip.amazonaws.com)
terraform init
terraform plan  -var="admin_cidr=${MY_IP}/32"
terraform apply -var="admin_cidr=${MY_IP}/32"
terraform output
```

# Inventaire Ansible

```bash
cd ../ansible
./generate_inventory.sh
cat inventory.ini
```

# Connexion et configuration

```bash
python3 -m pip install ansible
ansible -i inventory.ini web -m ping
ansible-playbook -i inventory.ini site.yml
ansible-playbook -i inventory.ini site.yml
```

Le second passage doit être majoritairement `ok` plutôt que `changed`.

# Vérification

```bash
PUBLIC_IP=$(terraform -chdir=../terraform output -raw public_ip)
curl "http://${PUBLIC_IP}"
```

# Nettoyage

```bash
cd ../terraform
MY_IP=$(curl -s https://checkip.amazonaws.com)
terraform destroy -var="admin_cidr=${MY_IP}/32"
rm -f ../ansible/inventory.ini
```
