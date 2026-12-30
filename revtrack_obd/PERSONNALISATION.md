# RevTrack OBD • Suivi de la personnalisation

Personnalisation reprise de l’Atelier 02.1 du 29 décembre 2026. Références utilisées pour les essais en simulation • cahier des charges 0.10, pages 5 à 7, éditeur de la maquette et captures du 29 décembre. Depuis l’Atelier 03, les réglages validés sont enregistrés localement.

## Vérifications à refaire après chaque évolution

| Fonction | Résultat attendu dans la simulation |
|---|---|
| Lecture et édition | Aucun engrenage au repos. Modifier révèle les engrenages et les commandes Page, Ajouter et Terminer sur les trois vues. Terminer verrouille de nouveau. |
| Format | Cadran + 4 × 4, grille 6 × 4 et grille 8 × 4 sur Route, Sport et Perso. La première dimension est le nombre de lignes en portrait. En grille entière, le grand bloc et les auxiliaires rejoignent les cases. |
| Grille | Un appui long déplace une tuile vers une zone libre ou échange deux tuiles de même taille. Une disposition impossible laisse la grille intacte. Une case libre ou Ajouter ouvre la fiche. Retirer libère une tuile dans la grille. |
| Sport | Rampe pour la combinaison Régime et Barre horizontale dans le grand emplacement. Les deux valeurs sous la rampe sont réglables. Le grand bloc et les auxiliaires ont des emplacements réservés en format cadran. |
| Pages Perso | Créer, sélectionner et supprimer avec confirmation. Les réglages sont propres au véhicule et au bloc. Deux tuiles peuvent montrer la même mesure avec des seuils différents. |
| Éditeur | Aperçu actualisé et mesures disponibles selon le profil. Le brouillon est indépendant du bloc. Valider l’applique, Annuler ou le retour Android dans la fiche l’abandonne. La rotation préserve le brouillon. |
| Formes et tailles | Valeur, barre horizontale, manomètre, courbe, barre verticale et voyant. Tailles filtrées selon la place et la forme. Tester un manomètre 3 × 3 à côté d’une barre 3 × 1. Les cadrans acceptent aussi 2 × 2 et 4 × 4. |
| Échelle | Bornes en unités de la mesure. Par défaut restaure les deux limites. Refus des bornes inversées. Le tracé se limite à l’échelle. Une huile simulée à 135 °C sur un cadran 50–130 conserve la valeur numérique de 135. |
| Couleurs | Valeur, jauge ou les deux. Couleur de base sous le premier seuil et couleur réglable par seuil. Auto N/B, thème, bleu, bleu clair, menthe, orange, rouge et violet. Auto N/B donne blanc de nuit et noir de jour. |
| Seuils | Sélection par pastille, ajout avec valeur proposée, suppression, retour aux alertes du profil, tri et refus des doublons. Sans seuil, la couleur est fixe et les alertes cessent. Chaque nom est indépendant de la couleur et du son. |
| Noms | Sans nom, Indicateur, Alerte, Alarme et nom personnalisé. Le nom actif se lit sur le grand cadran ou la rampe. Les autres noms actifs sont repris au-dessus de la grille hors édition. |
| Clignotement | Aucun, 2 s ou continu, sur les éléments choisis. Six vitesses de 0,5 à 2,5 Hz et aperçu visuel de 2 s. Les statistiques restent fixes. La réduction des animations du système est respectée. |
| Son | Écoute au toucher, y compris si on choisit deux fois le même son. Le bip au passage reste désactivé par défaut. Indicateur 880 Hz pendant 190 ms, Alerte 1 320 Hz pendant 240 ms, Alarme 1 500 Hz pendant 350 ms. |
| Rappels | Bip unique ou rappel après 5, 10, 15, 30, 60, 120 ou 300 secondes. Franchissement à la hausse, marge de réarmement et arrêt des rappels sous le seuil ou en l’absence de signal. Calcul sur la page active, application au premier plan, hors édition. |
| Stats | Minimum, moyenne et maximum indépendants dans chaque bloc, calculés depuis le début de la source. Une barre verticale étroite dispose les stats en colonne. |
| Navigation | Les onglets Affichage, Relevés, Véhicule et Réglages, l’historique des mises à jour et le formulaire local restent accessibles. Le changement de vue ou la rotation ne lancent ni n’arrêtent un relevé manuel. |

## Limites à garder visibles

- Les tests Flutter couvrent la logique, la génération des signaux sonores et des interactions avec les écrans. L’écoute dans le haut-parleur, la latence et le rendu sur le S25 physique restent à contrôler. Les captures n’attestent pas d’un essai matériel.
- La simulation et le diagnostic de démonstration restent isolés de la GT86. Aucun accès au boîtier Bluetooth et aucun effacement réel. Les seuils sont des exemples de présentation.
- Les changements validés et les relevés terminés sont enregistrés sur cet appareil. Les profils téléchargeables restent à développer. Le formulaire de retour n’envoie rien.
