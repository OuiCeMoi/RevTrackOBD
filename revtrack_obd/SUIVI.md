# RevTrack OBD • Mesures et profils

## Atelier 03 • Disponible en simulation

- La liste de démonstration est explicite par profil. GT86 et BRZ proposent dix valeurs de démonstration, le profil générique en propose cinq. Ces nombres ne préjugent pas de ce qui sera accessible sur la voiture.
- La recherche par nom, unité ou abréviation est commune à la fiche véhicule, à l’éditeur et aux relevés. Le filtre ne change pas la sélection.
- La démo ne génère plus de rapport engagé. Le seuil « Changer de rapport » reste une alerte basée sur le régime moteur.
- L’AFR équivalent essence est une conversion de présentation du lambda simulé multiplié par 14,7. Ce chiffre ne représente pas l’AFR physique de l’E85 de la GT86.
- Les voitures ajoutées à la main utilisent un profil générique local. Le garage et ses réglages survivent au redémarrage.
- Les listes de sélection sont limitées aux mesures proposées par le profil de simulation. Une catégorie vide disparaît. Le profil séparé Démo turbo comporte six mesures, dont la pression relative simulée. La pression turbo est absente de la GT86, de la BRZ et du profil standard.
- Chaque mesure proposée peut être tracée dans un relevé manuel puis exportée. Une interruption laisse un trou dans la courbe et une cellule vide dans le CSV.
- Les relevés terminés et les diagnostics simulés archivés sont conservés par voiture. Aucun profil technique n’est téléchargé. Il n’y a aucune lecture OBD réelle dans cette archive.

## Règles à respecter pour le futur mode connecté

| Cas | Condition pour afficher ou enregistrer |
|---|---|
| Mesure fournie par le calculateur | Confirmer la réponse sur la voiture, son interprétation, sa plage plausible, son unité et sa fraîcheur. Distinguer une valeur communiquée par le calculateur d’un capteur physique. |
| Calcul | Expliquer la formule et vérifier les entrées, leur origine, leur qualité, leur cohérence temporelle et leur disponibilité sur la période. Identifier la valeur comme calculée. |
| Donnée manquante ou périmée | Afficher un tiret, laisser un trou dans le relevé, suspendre les alertes et exclure les données manquantes des statistiques. Ne jamais injecter une valeur de démo ni remplacer une absence par zéro. |
| Rapport engagé | L’autoriser uniquement si une information explicite et vérifiée est disponible. Ne pas le déduire du régime et de la vitesse. |
| Consommation moyenne | Calculer 100 × volume consommé en litres / distance en kilomètres sur le même intervalle. Refuser une distance nulle ou trop faible, des interruptions ou une source de carburant non validée. Ne pas faire la moyenne arithmétique des valeurs instantanées. Vérifier la source pour la cartographie et le carburant de la GT86. |

## Profils à la demande • À réaliser

1. Distinguer la voiture enregistrée dans le garage du profil technique partagé par un modèle. Conserver un identifiant par véhicule, même pour deux voitures de même modèle.
2. Choisir marque, modèle, année, moteur et boîte. Télécharger le seul profil demandé avec sa version et la liste des mesures candidates. Conserver une copie locale utilisable hors connexion.
3. Contrôler le profil et sa compatibilité avant utilisation. Employer uniquement des définitions de données reconnues par l’application. Conserver la dernière version validée si une mise à jour échoue.
4. Comparer les possibilités du profil avec les réponses réelles du calculateur. Un profil téléchargé ne valide aucune mesure à lui seul. Pour un modèle absent du catalogue, proposer une détection standard en lecture seule.
5. Commencer sur la GT86 2012 BVM par l’eau, l’admission et l’huile. Valider chaque valeur séparément avec une source de comparaison, puis tester une coupure et une reconnexion sur le S25 Ultra.
6. Ne montrer dans les trois listes que les mesures validées pour cette voiture. Pour une pression turbo, vérifier la nature de la pression, la présence du capteur et la réponse du calculateur. Un nom de modèle, un turbo ou une pression absolue d’admission ne suffisent pas à eux seuls.
7. Étendre le catalogue GT86 selon les résultats des essais. Pour chaque nouvelle donnée, vérifier son unité, son origine, sa présence dans le sélecteur, le graphique, les statistiques et le CSV. Un changement de véhicule doit retirer les anciennes mesures de toutes les listes sans perdre les historiques.
