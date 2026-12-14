# Corriger la progression du README racine

## Constat et décision

- `README.md` présente actuellement dix démos numérotées et pointe vers des dossiers inexistants pour les démos 7 à 10.
- Les dossiers réels, dans `enonce/` et `solution/`, sont `07_tests_et_drift/`, `08_github_actions/`, `09_machine_cloud/` et `bonus_backend_distant/`.
- L'utilisateur confirme que les liens attendus sont les dossiers locaux, et non des dépôts GitHub externes. Présenter neuf démos numérotées et un bonus ; conserver les liens des démos 1 à 6.

## Modification

1. Modifier uniquement le `README.md` racine : dans la section Progression, remplacer les entrées 7 à 10 par les démos 7 (tests et drift), 8 (GitHub Actions), 9 (machine cloud), puis la démo bonus (backend distant), avec leurs descriptions existantes adaptées et les liens `./enonce/07_tests_et_drift/`, `./enonce/08_github_actions/`, `./enonce/09_machine_cloud/` et `./enonce/bonus_backend_distant/`.
2. Mettre à jour la phrase d'introduction qui annonce « dix démonstrations pratiques » pour préciser « neuf démonstrations et une démonstration bonus ». Ne pas renuméroter les autres supports ni modifier les fichiers de cours : les références internes à d'anciens numéros dans certains README dépassent la correction ciblée du README racine.

## Vérification

- Vérifier que chacun des dix liens locaux de la progression pointe vers un dossier `enonce/` existant et que les intitulés 7, 8, 9 et bonus concordent avec les titres des README correspondants.
- Contrôler le diff pour confirmer que seul le README racine a changé et que les descriptions restent cohérentes.

Pas de migration ni de déploiement : modification documentaire uniquement.
