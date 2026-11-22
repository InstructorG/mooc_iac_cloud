# Démo 10 — Déployer puis configurer automatiquement une machine cloud

## Objectif de la démo

Créer une VM n'est qu'une partie de l'automatisation.

Nous allons montrer trois responsabilités complémentaires :

```text
Terraform
   │ provisionne réseau + VM
   ▼
cloud-init
   │ initialise la machine au premier démarrage
   ▼
Ansible
   │ configure l'état applicatif
   ▼
Nginx opérationnel
```

Cette démo part volontairement presque from scratch par rapport à l'ancien atelier : Ansible n'est plus utilisé pour zipper des fichiers localement, mais pour **configurer réellement une machine distante**.

---

# 1. Préparer l'infrastructure publique

Terraform doit créer :

```text
VPC 10.50.0.0/16
 └── subnet public 10.50.1.0/24
      ├── Internet Gateway + route 0.0.0.0/0
      ├── Security Group
      │    ├── HTTP 80 depuis Internet
      │    └── SSH 22 uniquement depuis votre IP
      └── EC2 Amazon Linux 2023
```

Compléter `terraform/main.tf`.

---

# 2. Limiter l'accès SSH à l'adresse de démonstration

Récupérer l'adresse IP publique du poste :

```bash
MY_IP=$(curl -s https://checkip.amazonaws.com)
echo "$MY_IP"
```

Nous passerons ensuite :

```text
admin_cidr = <MY_IP>/32
```

Ainsi, le port SSH n'est pas ouvert à `0.0.0.0/0`.

---

# 3. Générer une clé SSH pour la démo

Pour rendre l'atelier autonome, Terraform crée temporairement une paire de clés :

```text
tls_private_key
      │
      ├── aws_key_pair       → clé publique dans AWS
      └── local_sensitive_file → clé privée sur le poste
```

> Cette approche est pratique pour une démo, mais une clé privée générée par Terraform se retrouve aussi dans le state. En production, préférer une gestion de secrets/accès dédiée ou AWS Systems Manager.

---

# 4. Ajouter le bootstrap cloud-init

Le fichier `terraform/cloud-init.yaml` est exécuté par la VM au premier démarrage.

Il :

- met à jour le système de packages ;
- garantit la présence de Python 3 pour Ansible ;
- écrit `/etc/mooc-bootstrap.txt` ;
- crée un marqueur `/tmp/cloud-init-ready`.

Dans l'instance EC2, ajouter :

```hcl
user_data = ..............................................................
```

---

# 5. Déployer la machine

Depuis `terraform/` :

```bash
terraform init
terraform plan  -var="admin_cidr=${MY_IP}/32"
terraform apply -var="admin_cidr=${MY_IP}/32"
```

Afficher :

```bash
terraform output
```

À ce stade, la VM existe et cloud-init a commencé son travail, mais Nginx n'est pas encore notre état applicatif géré par Ansible.

---

# 6. Générer l'inventaire Ansible depuis les outputs Terraform

Depuis `ansible/` :

```bash
./generate_inventory.sh
cat inventory.ini
```

L'inventaire doit contenir l'IP publique de la VM et le chemin de la clé privée générée par Terraform.

Cette étape montre comment les **outputs Terraform peuvent alimenter un outil suivant dans la chaîne**.

---

# 7. Tester la connexion Ansible

Installer Ansible si nécessaire :

```bash
python3 -m pip install ansible
```

Puis :

```bash
ansible -i inventory.ini web -m ping
```

---

# 8. Appliquer la configuration

Le playbook `site.yml` doit :

1. attendre que la machine soit joignable ;
2. installer Nginx ;
3. déposer une page HTML ;
4. activer et démarrer le service.

Exécuter :

```bash
ansible-playbook -i inventory.ini site.yml
```

Rejouer immédiatement la même commande :

```bash
ansible-playbook -i inventory.ini site.yml
```

Observer que les tâches déjà conformes n'ont plus besoin d'être modifiées : la gestion de configuration vise elle aussi un **état cible**.

---

# 9. Vérifier le résultat

Depuis le navigateur ou le terminal :

```bash
PUBLIC_IP=$(terraform -chdir=../terraform output -raw public_ip)
curl "http://${PUBLIC_IP}"
```

La page doit mentionner :

```text
Infrastructure provisionnée par Terraform
Bootstrap réalisé par cloud-init
Configuration applicative réalisée par Ansible
```

---

# 10. Prendre du recul

Les outils ne sont pas interchangeables :

```text
Terraform     → Quelles capacités cloud doivent exister ?
cloud-init    → Que faut-il préparer au premier boot ?
Ansible       → Quel état système/applicatif la machine doit-elle conserver ?
```

Le résultat est une chaîne d'automatisation complète, où chaque brique possède une responsabilité claire.

---

# 11. Nettoyage de la démo

Depuis `terraform/` :

```bash
MY_IP=$(curl -s https://checkip.amazonaws.com)
terraform destroy -var="admin_cidr=${MY_IP}/32"
```

Terraform supprime :

- l'instance EC2 ;
- la clé publique AWS ;
- le fichier local `demo-key.pem` ;
- le Security Group ;
- la route et l'Internet Gateway ;
- le subnet ;
- le VPC.

Supprimer également l'inventaire généré :

```bash
rm -f ../ansible/inventory.ini
```

---

# Ce qu'il faut retenir

- Terraform provisionne les ressources cloud.
- cloud-init réalise le bootstrap de la machine au premier démarrage.
- Les outputs Terraform peuvent alimenter dynamiquement un inventaire Ansible.
- Ansible applique une configuration système de façon idempotente.
- Une chaîne automatisée efficace sépare clairement provisioning, bootstrap et configuration.
