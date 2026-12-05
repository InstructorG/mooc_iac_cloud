# Démo 4 — Créer sa première infrastructure AWS avec Terraform

## Objectif de la démo

Nous allons maintenant remplacer une succession de clics dans la console AWS par une description déclarative d'une petite infrastructure.

```mermaid
flowchart TD
    subgraph VPC["VPC — 10.10.0.0/16"]
        subgraph SUBNET["Subnet — 10.10.1.0/24"]
            EC2["Instance EC2"]
        end
        SG["Security Group"]
        SG ---|Contrôle le trafic| EC2
    end
```

La démo met en évidence les **références entre ressources**. Terraform déduit de ces références les dépendances et l'ordre d'exécution nécessaire.

L'instance ne dispose pas d'adresse IP publique. Aucun accès entrant ni accès direct à Internet n'est prévu dans cette architecture.

> L'instance EC2 utilisée est volontairement petite, mais elle peut générer des coûts. Exécuter la section de nettoyage à la fin de la démo.

## Prérequis

- Terraform et le provider AWS configurés comme dans la démo 2
- Un profil AWS local sélectionné et des permissions permettant de créer et de supprimer les ressources EC2 et VPC de la démo
- Le fichier `versions.tf` fourni dans le projet

Vérifier l'identité AWS utilisée avant de commencer :

```bash
aws sts get-caller-identity
```

Dans le fichier `main.tf`, nous allons progressivement déclarer les ressources de notre infrastructure.

---

# 1. Retrouver une AMI plutôt que la coder en dur

Nous voulons utiliser la dernière image standard Amazon Linux 2023 x86_64 publiée par Amazon et correspondant à nos filtres dans la région configurée.

Compléter la data source :

```hcl
data "aws_ami" "al2023" {
  most_recent = ........................................................
  owners      = [........................................................]

  filter {
    name   = "name"
    values = [........................................................]
  }

  filter {
    name   = "virtualization-type"
    values = [........................................................]
  }
}
```

Une data source lit une information existante. Elle ne crée pas de ressource.

L'identifiant de l'image sélectionnée sera accessible avec `data.aws_ami.al2023.id`.

---

# 2. Créer le VPC

Ajouter un VPC avec une plage d'adresses IPv4 `10.10.0.0/16` :

```hcl
resource "aws_vpc" "main" {
  cidr_block           = ........................................................
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = ........................................................
  }
}
```

Le VPC sera la ressource racine de notre topologie réseau.

---

# 3. Créer le subnet

Créer un subnet dans la plage `10.10.1.0/24`. Il doit être rattaché au VPC à l'aide d'une référence Terraform :

```hcl
resource "aws_subnet" "app" {
  vpc_id                  = ........................................................
  cidr_block              = ........................................................
  map_public_ip_on_launch = false

  tags = {
    Name = "mooc-iac-subnet"
  }
}
```

La référence crée implicitement une dépendance : le VPC doit exister avant le subnet. Il n'est pas nécessaire de connaître à l'avance l'identifiant AWS du VPC.

---

# 4. Ajouter le Security Group

Créer un Security Group rattaché au VPC, puis une règle egress autorisant le trafic sortant en IPv4 :

```hcl
resource "aws_security_group" "app" {
  name_prefix = "mooc-iac-"
  description = "Security group for the IaC MOOC demo"
  vpc_id      = ........................................................

  tags = {
    Name = "mooc-iac-sg"
  }
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = ........................................................
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
```

Le Security Group est associé à l'instance et appartient au VPC. Il n'est pas une ressource contenue dans le subnet.

Aucun port entrant n'est nécessaire dans cette démonstration. La règle egress autorise le trafic sortant, mais ne fournit pas à elle seule une route vers Internet.

---

# 5. Créer l'instance EC2

Compléter l'instance de type `t3.micro` afin qu'elle utilise l'AMI, le subnet et le Security Group précédents :

```hcl
resource "aws_instance" "app" {
  ami                         = ........................................................
  instance_type               = ........................................................
  subnet_id                   = ........................................................
  vpc_security_group_ids      = [........................................................]
  associate_public_ip_address = false

  tags = {
    Name        = "mooc-iac-instance"
    Environment = "demo"
  }
}
```

Les références aux autres ressources permettent de construire une infrastructure cohérente sans coder leurs identifiants en dur.

---

# 6. Vérifier puis planifier

```bash
terraform init
terraform fmt
terraform validate
terraform plan
```

Pour un premier déploiement avec un state vide, le plan doit annoncer la création de cinq ressources : le VPC, le subnet, le Security Group, sa règle egress et l'instance EC2.

```text
Plan: 5 to add, 0 to change, 0 to destroy.
```

L'AMI est lue par la data source. Elle n'est pas créée par Terraform. Certains identifiants de ressources seront connus seulement après leur création.

On peut aussi générer la représentation du graphe de dépendances au format DOT :

```bash
terraform graph > graph.dot
```

Si Graphviz est installé, convertir le graphe en image :

```bash
dot -Tsvg graph.dot -o graph.svg
```

---

# 7. Appliquer l'infrastructure

```bash
terraform apply
```

Lire le plan proposé avant de confirmer l'application.

Le fichier `outputs.tf` fourni expose l'identifiant de l'instance et son adresse IP privée :

```hcl
output "instance_id" {
  value = aws_instance.app.id
}

output "private_ip" {
  value = aws_instance.app.private_ip
}
```

Afficher les outputs après l'application :

```bash
terraform output
```

Vérifier dans la console AWS, dans la région configurée :

- Le VPC et le subnet possèdent les plages d'adresses attendues
- Le Security Group appartient au VPC et est associé à l'instance
- L'instance EC2 appartient au subnet créé par Terraform
- L'instance possède une adresse IP privée et aucune adresse IP publique

---

# 8. Modifier une propriété

Changer le tag `Environment` de l'instance :

```hcl
Environment = "........................................................"
```

Relancer le plan :

```bash
terraform plan
```

À configuration identique par ailleurs et avec la même AMI sélectionnée, Terraform propose une modification **in-place** du tag, sans remplacer l'instance.

```text
Plan: 0 to add, 1 to change, 0 to destroy.
```

Le symbole `~` dans le plan indique une mise à jour sur place.

Appliquer la modification après avoir vérifié le plan :

```bash
terraform apply
```

Vérifier dans la console AWS que le tag a changé et que l'identifiant de l'instance est resté identique.

---

# 9. Prendre du recul

La configuration forme désormais un graphe de dépendances. Dans ce schéma, les flèches vont des prérequis vers les ressources qui en dépendent :

```mermaid
flowchart LR
    AMI["data.aws_ami.al2023"] --> EC2["aws_instance.app"]
    VPC["aws_vpc.main"] --> SUB["aws_subnet.app"]
    VPC --> SG["aws_security_group.app"]
    SUB --> EC2
    SG --> EC2
    SG --> RULE["aws_vpc_security_group_egress_rule.all"]
```

Nous n'avons pas codé un ordre impératif de commandes AWS. Nous avons décrit les relations entre les objets et Terraform calcule l'ordre d'exécution.

Le subnet et le Security Group dépendent tous les deux du VPC. Ils peuvent être créés en parallèle. L'instance dépend du subnet, du Security Group et de l'image sélectionnée. La règle egress dépend du Security Group, mais l'instance ne dépend pas directement de cette règle.

Terraform utilise également ces dépendances pour déterminer l'ordre de destruction. Les ressources dépendantes sont supprimées avant celles dont elles dépendent.

---

# 10. Nettoyage de la démo

Afficher d'abord le plan de destruction :

```bash
terraform plan -destroy
```

Puis supprimer toutes les ressources AWS gérées par cette configuration :

```bash
terraform destroy
```

Vérifier le plan proposé avant de confirmer la destruction.

Dans la console AWS, vérifier que les ressources de la démo ont bien été supprimées :

- L'instance EC2 est terminée (elle peut rester temporairement visible dans la console)
- Le volume EBS racine associé a été supprimé
- Le Security Group et sa règle egress ont été supprimés
- Le subnet et le VPC ont été supprimés

L'AMI Amazon Linux 2023 consultée par la data source n'est pas supprimée, car elle n'est pas gérée par notre configuration.

---

# Ce qu'il faut retenir

- Une infrastructure AWS peut être décrite comme un ensemble de ressources liées par des références
- Une référence Terraform crée une dépendance sans imposer manuellement un ordre de commandes
- Les data sources permettent de réutiliser des informations déjà présentes dans AWS
- `terraform plan` permet de distinguer création, modification, remplacement et destruction avant l'exécution
- Terraform exploite le graphe de dépendances pour organiser la création et la destruction des ressources
