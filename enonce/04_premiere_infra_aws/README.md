# Démo 4 — Créer sa première infrastructure AWS avec Terraform

## Objectif de la démo

Nous allons maintenant remplacer une succession de clics AWS par une description déclarative d'une petite infrastructure :

```text
VPC
 └── Subnet
      └── Security Group
           └── EC2
```

La démo met surtout en évidence les **références entre ressources**. Terraform déduit de ces références l'ordre de création.

> L'instance EC2 utilisée est volontairement petite, mais elle peut générer des coûts. Exécutez la section de nettoyage à la fin de la démo.

---

# 1. Retrouver une AMI plutôt que la coder en dur

Nous voulons utiliser la dernière image Amazon Linux 2023 disponible dans la région.

Compléter la data source :

```hcl
data "aws_ami" "al2023" {
  most_recent = ........................................................
  owners      = [.......................................................]

  filter {
    name   = "name"
    values = [..........................................................]
  }
}
```

Une data source lit une information existante ; elle ne crée pas de ressource.

---

# 2. Créer le VPC

Ajouter :

```hcl
resource "aws_vpc" "main" {
  cidr_block = ..........................................................

  tags = {
    Name = ..............................................................
  }
}
```

Le VPC sera la ressource racine de notre petite topologie.

---

# 3. Créer le subnet

Le subnet doit être rattaché au VPC à l'aide d'une référence Terraform :

```hcl
resource "aws_subnet" "app" {
  vpc_id     = ..........................................................
  cidr_block = ..........................................................
}
```

La référence crée implicitement une dépendance : le VPC doit exister avant le subnet.

---

# 4. Ajouter le Security Group

Créer un Security Group rattaché au VPC, puis une règle egress autorisant le trafic sortant.

```hcl
resource "aws_security_group" "app" {
  vpc_id = ..............................................................
  # ...
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = ...................................................
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
```

Aucun port entrant n'est nécessaire dans cette première démonstration.

---

# 5. Créer l'instance EC2

Compléter l'instance afin qu'elle utilise l'AMI, le subnet et le Security Group précédents :

```hcl
resource "aws_instance" "app" {
  ami                    = ...............................................
  instance_type          = ...............................................
  subnet_id              = ...............................................
  vpc_security_group_ids = [.............................................]

  tags = {
    Name        = "mooc-iac-instance"
    Environment = "demo"
  }
}
```

---

# 6. Vérifier puis planifier

```bash
terraform init
terraform fmt
terraform validate
terraform plan
```

Observer dans le plan que plusieurs ressources sont créées et que leurs attributs font référence les uns aux autres.

On peut aussi générer la représentation du graphe :

```bash
terraform graph > graph.dot
```

---

# 7. Appliquer l'infrastructure

```bash
terraform apply
```

Après validation, afficher les outputs :

```bash
terraform output
```

Vérifier également dans la console AWS que l'instance appartient bien au subnet et au VPC créés par Terraform.

---

# 8. Modifier une propriété

Changer le tag `Environment` de l'instance :

```hcl
Environment = "........................................................"
```

Relancer `terraform plan` et observer que Terraform propose une modification **in-place** plutôt qu'une recréation complète de l'infrastructure.

---

# 9. Prendre du recul

La configuration forme désormais un graphe de dépendances :

```text
data.aws_ami.al2023 ───────────────┐
                                   ▼
aws_vpc.main → aws_subnet.app → aws_instance.app
       │                           ▲
       └→ aws_security_group.app ──┘
```

Nous n'avons pas codé un ordre impératif de commandes AWS. Nous avons décrit les relations entre les objets et Terraform calcule l'ordre d'exécution.

---

# 10. Nettoyage de la démo

Afficher d'abord le plan de destruction :

```bash
terraform plan -destroy
```

Puis supprimer toutes les ressources :

```bash
terraform destroy
```

Vérifier dans AWS que l'instance EC2, le Security Group, le subnet et le VPC de la démo ont disparu.

---

# Ce qu'il faut retenir

- Une infrastructure AWS peut être décrite comme un ensemble de ressources liées par des références.
- Une référence Terraform crée une dépendance sans imposer manuellement un ordre de commandes.
- Les data sources permettent de réutiliser des informations déjà présentes dans AWS.
- `plan` permet de distinguer création, mise à jour et destruction avant l'exécution.
