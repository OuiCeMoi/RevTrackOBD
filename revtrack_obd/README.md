# RevTrack OBD • Atelier 03

## Installation depuis l’Atelier 02.2

1. Si l’ancienne appli tourne encore, copie dans un fichier chaque CSV que tu veux garder. Fais des captures de tes réglages préférés. L’Atelier 02.2 les conservait uniquement en mémoire et ne peut pas les transférer automatiquement.
2. Appuie sur `q` dans le terminal qui exécute Flutter. Laisse l’émulateur ouvert.
3. Extrais cette archive en dehors du projet. Sauvegarde tes dossiers `lib`, `test`, `pubspec.yaml` et `pubspec.lock` à l’extérieur du projet. Si tu as modifié toi-même le code, compare ces modifications avant de les reporter.
4. Remplace entièrement les dossiers `lib` et `test` de `revtrack_obd` par ceux du ZIP. Tu dois obtenir `lib/main.dart`, `lib/demarrage.dart`, `lib/stockage.dart` et `test/atelier_03_test.dart`. Garde tes fichiers pubspec et tes dossiers Android et iOS.
5. Ouvre le terminal de VS Code à la racine du projet. Exécute les commandes une par une. La première déclare la bibliothèque qui donne accès au dossier privé de l’application. Elle actualise les dépendances. L’Atelier 02.2 inclut déjà audioplayers.

```powershell
flutter pub add path_provider
flutter analyze
flutter test
flutter run -d emulator-5554
```

Si le numéro du simulateur change, cherche-le avec `flutter devices`. Pour revenir à 02.2, ferme Flutter, remets les dossiers et les deux fichiers pubspec sauvegardés puis lance `flutter pub get`.

## Essai guidé

1. À l’ouverture, repère les trois bandes bleues, le nom et la barre animée. L’écran Flutter reste visible au moins 1,5 seconde. Il attend aussi la fin de la lecture du garage. Le délai ne se répète ni à la rotation ni au simple retour depuis l’arrière-plan. L’icône du lanceur Android et l’écran système qui précède Flutter restent inchangés.
2. Sur la GT86, choisis **Route → Modifier → engrenage → Mesure**. Cherche « turbo ». Aucun résultat. Efface le filtre et sélectionne **Températures** pour retrouver l’huile, l’eau et l’air d’admission. Change une échelle, valide et termine l’édition.
3. Dans **Relevés**, choisis le préréglage Températures. Choisis ensuite la catégorie Moteur et vitesse et coche Régime. Le compteur passe à quatre. Lance un relevé, attends quelques secondes et appuie sur **Arrêter et conserver**. Le curseur des courbes et le CSV sont disponibles.
4. Dans **Véhicule → Changer de véhicule**, choisis **Démo turbo**. Vérifie que le filtre **Pressions** propose la pression turbo dans l’éditeur et les relevés. Le profil de la GT86 reste inchangé. Pour ajouter ta propre voiture, choisis **Ajouter un véhicule**. Elle utilise provisoirement le profil générique simulé.
5. Reviens à la GT86, choisis un autre thème et quitte avec `q`. Relance avec `flutter run -d emulator-5554`. Vérifie le thème, l’échelle, la voiture ajoutée et l’historique des relevés.
6. Coupe **Réglages → Simulation des données**. Les valeurs sont absentes, les nouvelles sélections et l’enregistrement sont bloqués. Les anciennes courbes restent consultables et marquées comme simulations. Réactive la simulation pour continuer l’atelier.

## Ce qui reste sur l’appareil

- Le garage, la voiture active, le thème, l’accent et l’activation de la simulation.
- Pour chaque véhicule, la dernière vue, les grilles, les indicateurs, leurs statistiques activées, les échelles et les seuils validés, les paramètres sonores, le choix des mesures et les rapports de diagnostic simulés archivés.
- Les relevés terminés, avec leurs échantillons, sont enregistrés séparément. Le démarrage et l’arrêt restent manuels. Les valeurs instantanées, les statistiques de conduite en cours, les modifications non validées et un enregistrement interrompu ne sont pas restaurés.
- Une désinstallation ou un effacement des données locales peut supprimer la sauvegarde. Garde une copie CSV des relevés importants. Il n’y a pas de synchronisation en ligne.

## Pour comprendre le code

- `lib/demarrage.dart` gère la première image, le délai minimal et le chargement simultané. Pour ajuster la durée, cherche `milliseconds: 1500`.
- `lib/stockage.dart` convertit les réglages en JSON et reconstitue les grilles. Il écrit chaque courbe terminée dans un fichier séparé puis remplace l’index du garage.
- `lib/mesures.dart` définit les catalogues simulés. Les catégories viennent de la liste de mesures du profil. `lib/catalogue.dart` contient les filtres communs et `lib/releves.dart` utilise le même catalogue.
- `test/atelier_03_test.dart` vérifie notamment les écritures sur disque, la relance, les profils, les catégories et le délai d’ouverture.

Cette version est destinée à la simulation Flutter. Elle ne contient ni lecture Bluetooth ni téléchargement de définitions de véhicule. Les prochaines validations sont décrites dans SUIVI.md.
