# Démo 1 — Déployer une infrastructure AWS manuellement : où apparaissent les limites ?

## Objectif de la démo

Dans cette démo, nous allons construire une petite infrastructure AWS **uniquement depuis la console**.

L'objectif n'est pas d'apprendre toute la console AWS. Nous voulons surtout observer ce qui se passe lorsque plusieurs ressources doivent être créées, reliées et configurées manuellement.

À la fin de la démo, nous nous poserons quatre questions :

- Peut-on reproduire exactement cette infrastructure ?
- Peut-on savoir facilement qui a modifié quoi ?
- Peut-on revenir rapidement à un état précédent ?
- Peut-on supprimer proprement toutes les ressources créées ?

---

## Architecture cible

Nous voulons permettre à une fonction Lambda de lire un fichier CSV stocké dans S3.

```text
plantes.csv
    │
    ▼
┌─────────────┐
│  Bucket S3  │
└─────────────┘
    ▲
    │ s3:GetObject
    │
┌─────────────┐
│   Lambda    │
└─────────────┘
    ▲
    │
┌─────────────┐
│  Rôle IAM   │
└─────────────┘
```

---

## Prérequis

- Un compte AWS ou un environnement sandbox fourni pour la formation.
- Des permissions permettant de créer :
  - un bucket S3 ;
  - une fonction Lambda ;
  - un rôle ou une policy IAM.
- Une région AWS commune pour les ressources de la démo.

> **Important :** n'utilisez pas de compte root pour réaliser la démo.

---

# 1. Créer le bucket S3

Depuis la console AWS :

1. Ouvrir **Amazon S3**.
2. Cliquer sur **Create bucket**.
3. Choisir un nom unique.

Nom utilisé pendant la démo :

```text
............................................................
```

4. Conserver la région prévue pour la formation.
5. Conserver le blocage de l'accès public.
6. Créer le bucket.

### À observer

À ce stade, le choix du nom, de la région et des options du bucket existe uniquement dans AWS.

**Question : où est décrite cette configuration pour pouvoir la reproduire ?**

```text
............................................................
```

---

# 2. Ajouter le fichier à lire

Dans le bucket :

1. Cliquer sur **Upload**.
2. Ajouter le fichier `plantes.csv`.
3. Valider l'upload.

Le fichier utilisé dans la démo contient par exemple :

```csv
nom,categorie
............................................................
............................................................
............................................................
```

Noter le nom exact du fichier :

```text
CSV_KEY = ..................................................
```

---

# 3. Créer la fonction Lambda

Depuis la console AWS :

1. Ouvrir **AWS Lambda**.
2. Cliquer sur **Create function**.
3. Choisir **Author from scratch**.
4. Nommer la fonction :

```text
............................................................
```

5. Choisir un runtime Python disponible dans l'environnement.
6. Laisser AWS créer un rôle d'exécution de base.
7. Créer la fonction.

---

# 4. Ajouter le code de la Lambda

La fonction doit :

1. récupérer le nom du bucket ;
2. récupérer le nom du fichier ;
3. lire l'objet dans S3 ;
4. renvoyer son contenu.

Compléter le code :

```python
import os
import boto3

s3 = boto3.client("s3")

def lambda_handler(event, context):
    bucket = ............................................................
    key = ...............................................................

    obj = s3.get_object(
        Bucket=..........................................................,
        Key=.............................................................
    )

    csv_text = obj["Body"].read().decode("utf-8")

    return {
        "statusCode": 200,
        "body": .........................................................
    }
```

Déployer la nouvelle version du code.

---

# 5. Configurer les variables d'environnement

Dans la configuration de la Lambda, ajouter :

```text
BUCKET_NAME = ...........................................................
CSV_KEY     = ...........................................................
```

Ces valeurs relient maintenant la fonction à notre bucket S3.

### À observer

Le nom du bucket existe désormais à plusieurs endroits :

- dans S3 ;
- dans la configuration de Lambda ;
- bientôt dans une policy IAM.

**Question : que se passe-t-il si le bucket change de nom ?**

```text
............................................................
```

---

# 6. Tester une première fois

Créer un événement de test vide :

```json
{}
```

Lancer la Lambda.

Résultat attendu à ce stade :

```text
............................................................
```

### Pourquoi ?

La fonction possède un rôle d'exécution, mais ce rôle n'a pas encore le droit de lire notre objet S3.

Nous avons créé les ressources, mais elles ne forment pas encore un système cohérent.

---

# 7. Autoriser la Lambda à lire le bucket

Depuis la Lambda :

1. Ouvrir **Configuration > Permissions**.
2. Ouvrir le rôle IAM associé à la fonction.
3. Ajouter une permission permettant de lire les objets du bucket.

Compléter la policy :

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "............................................................"
      ],
      "Resource": "arn:aws:s3:::......................................../*"
    }
  ]
}
```

Enregistrer la policy.

---

# 8. Tester à nouveau

Relancer le même événement :

```json
{}
```

Cette fois, la fonction doit retourner :

```text
............................................................
```

Nous avons maintenant une infrastructure fonctionnelle.

---

# 9. Prendre du recul sur ce que nous venons de faire

Notre infrastructure fonctionne. Avant de passer à la suite, prenons un instant pour observer ce que cette approche manuelle implique.

### Reproductibilité

> Si nous devons créer demain un environnement `PROD` identique, comment pouvons-nous garantir que tous les clics, paramètres et choix seront reproduits exactement ?

### Traçabilité

> Si une permission IAM, une variable Lambda ou une option du bucket est modifiée, comment pouvons-nous savoir ce qui a changé, par qui et pour quelle raison ?

### Retour arrière

> Si une modification casse l'infrastructure, comment retrouver précisément l'état précédent et le restaurer ?

### Travail en équipe

> Si plusieurs personnes interviennent sur cette infrastructure, comment éviter les différences de configuration ou les modifications contradictoires ?

### Nettoyage

> Si nous voulons supprimer complètement cet environnement, comment être certains de retrouver toutes les ressources créées et de ne rien oublier ?

Ces questions vont nous servir de transition vers l'Infrastructure as Code.

---

# 10. Conclusion

Notre infrastructure fonctionne, mais sa définition est dispersée entre plusieurs écrans AWS.

```text
Console AWS
   │
   ├── S3
   │    └── configuration du bucket
   │
   ├── Lambda
   │    ├── code
   │    └── variables d'environnement
   │
   └── IAM
        └── permissions
```

Le problème n'est donc pas de savoir **créer une ressource**.

Le problème apparaît lorsqu'il faut :

- reproduire l'environnement ;
- faire évoluer l'infrastructure ;
- travailler à plusieurs ;
- contrôler les changements ;
- revenir en arrière ;
- supprimer proprement les ressources.

Dans le chapitre suivant, nous allons déplacer progressivement ces décisions **du clic vers le code**.

---

# Nettoyage de la démo

À la fin de la démonstration, supprimer les ressources créées manuellement.

```text
1. .....................................................................
2. .....................................................................
3. .....................................................................
```

> Vérifier qu'aucune ressource de la démo n'est encore facturée.
