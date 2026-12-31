RevTrack OBD – Lancer le S25 Ultra virtuel sous Windows

1. Utilise « Extraire tout » sur le ZIP. Place Lancer-S25.cmd sur ton Bureau.
2. Double-clique sur Lancer-S25.cmd chaque fois que tu veux utiliser le S25.
   Tu peux garder VS Code ouvert. Inutile de lancer le simulateur une deuxième fois.
3. Pour le premier essai, ferme le S25 dans Device Manager avec Stop.
   Lance le fichier, attends le démarrage, ferme le S25 puis essaie à nouveau.

Le fichier utilise Windows PowerShell et le SDK déjà installé dans
%LOCALAPPDATA%\Android\Sdk. Il recherche le profil S25_Ultra_simu ou, à défaut,
un seul profil dont le nom contient S25. Si le choix est ambigu, il s’arrête.
Il lance le S25 au besoin, attend sa fenêtre autonome (90 secondes au maximum)
et applique les mêmes appels ShowWindow et SetWindowPos que ton script.
La fenêtre est ramenée à 80 pixels du bord gauche et 60 pixels du haut,
sans changement volontaire de sa taille.

Si une erreur apparaît, conserve le texte affiché. Si la fenêtre est intégrée
à Android Studio dans Running Devices, elle se gère depuis ce panneau.
Pour utiliser le lanceur en fenêtre autonome, arrête l’émulateur intégré puis
relance le fichier depuis le Bureau.

Tu peux lire le fichier dans le Bloc-notes avant utilisation. Le lanceur ne
demande pas les droits administrateur et ne modifie ni le registre, ni le
projet Flutter, ni la configuration de l’émulateur. Pour l’enlever, il suffit
de supprimer le fichier Lancer-S25.cmd.
