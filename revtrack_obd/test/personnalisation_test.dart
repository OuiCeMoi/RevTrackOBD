import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:revtrack_obd/affichage.dart';
import 'package:revtrack_obd/mesures.dart';
import 'package:revtrack_obd/main.dart';
import 'package:revtrack_obd/sons.dart';
import 'package:revtrack_obd/theme.dart';

void main() {
  test('Les trois sons ont la durée, la fréquence et le niveau prévus', () {
    int pic = 0;
    for (final son in Son.values) {
      final onde = son.onde();
      final data = ByteData.sublistView(onde);
      expect(String.fromCharCodes(onde.take(4)), 'RIFF');
      expect(data.getUint32(24, Endian.little), 48000);
      expect(onde.length, 44 + 96 * son.ms);
      int passages = 0, precedent = 0, max = 0;
      for (int i = 44; i < onde.length; i += 2) {
        final v = data.getInt16(i, Endian.little);
        // Pendant le fondu final le signal passe sous un pas de quantification.
        // On mesure la hauteur sur les 100 premières millisecondes.
        if (i < 44 + 9600 && v > 0 && precedent <= 0) passages++;
        if (max < v) max = v;
        precedent = v;
      }
      expect(passages * 10, son.hz);
      if (son == Son.alarme) expect(max, greaterThan(pic * 2));
      pic = max;
    }
  });
  test('Franchissement, rappel, marge de réarmement et perte de signal', () {
    final b = Bloc(Mesure.huile);
    final s = b.alertes.seuils.last
      ..bip = true
      ..rappel = 30;
    final suivi = SuiviSonore();
    Son? mesure(int t, double? v) => suivi.suivre([b], {Mesure.huile: ?v}, Duration(seconds: t));
    expect(mesure(0, 100), isNull);
    expect(mesure(1, 115), Son.alarme);
    expect(mesure(30, 120), isNull);
    expect(mesure(31, 120), Son.alarme);
    expect(mesure(32, 114.9), isNull);
    expect(mesure(33, 115), isNull);
    expect(mesure(34, 114), isNull);
    expect(mesure(35, 120), Son.alarme);
    expect(mesure(36, null), isNull);
    expect(mesure(65, 118), isNull);
    expect(mesure(66, 110), isNull);
    expect(mesure(98, 110), isNull);
    s.rappel = 0;
    expect(mesure(99, 125), Son.alarme);
    expect(mesure(160, 125), isNull);
    b.alertes.seuils.clear();
    expect(mesure(190, 130), isNull);
  });
  test('Sortie de cadran, cible de couleur et thème', () {
    final b = Bloc(Mesure.huile);
    expect(b.fraction(135), 1);
    expect(b.mesure.format(135), '135');
    final nuit = themeRevTrack(Brightness.dark).colorScheme;
    final jour = themeRevTrack(Brightness.light).colorScheme;
    expect(Encre.auto.couleur(nuit), Colors.white);
    expect(Encre.auto.couleur(jour), Colors.black);
    b.alertes.cible = Cible.jauge;
    expect(b.alertes.couleur(nuit, 135, chiffre: true), nuit.onSurface);
    expect(b.couleur(nuit, 135), Encre.rouge.couleur(nuit));
    b.alertes.cible = Cible.chiffre;
    expect(b.alertes.couleur(nuit, 135, chiffre: true), Encre.rouge.couleur(nuit));
    expect(b.couleur(nuit, 135), nuit.primary);
  });
  test('Formats Route et Sport réversibles avec grand bloc et auxiliaires', () {
    for (final profil in Profil.values) {
      for (final page in Disposition.initiales(profil)) {
        final g = page.grille;
        final principal = g.grand;
        final tous = [principal, ...g.auxiliaires, ...g.cases.map((c) => c.bloc)];
        for (final n in [6, 8, 4]) {
          expect(g.changerFormat(n, profil), isTrue);
          final contenu = [
            if (n == 4) ...[g.grand, ...g.auxiliaires],
            ...g.cases.map((c) => c.bloc),
          ];
          expect(contenu, unorderedEquals(tous));
          expect(g.grand, same(principal));
        }
      }
    }
  });
  test('Grille pleine, changement de format impossible sans perte', () {
    final g = Grille(Profil.gt86)..lignes = 8;
    for (int i = 0; i < 8; i++) {
      g.cases.add(Placement(Bloc(Mesure.eau), (1, 4), 0, i));
    }
    expect(g.changerFormat(4, Profil.gt86), isFalse);
    expect(g.lignes, 8);
    expect(g.cases.length, 8);
  });
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await t.pump();
    await t.pump(const Duration(milliseconds: 340));
  }

  Future<void> ouvrir(WidgetTester t, {Size taille = const Size(412, 892)}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = taille;
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(const RevTrack());
    await tap(t, find.text('Modifier'));
    await tap(t, find.byTooltip('Régler Temp. d’eau'));
  }

  testWidgets('Brouillon, six formes, remise à zéro, stats et validation sur Route', (t) async {
    await ouvrir(t);
    final page = t.widget<Affichage>(find.byType(Affichage)).pages[0];
    final eau = page.grille.cases.first.bloc;
    for (final n in [
      'Voyant',
      'Valeur',
      'Manomètre',
      'Barre verticale',
      'Courbe',
      'Barre horizontale',
    ]) {
      await tap(t, find.text(n).first);
      expect(t.takeException(), isNull);
    }
    await tap(t, find.byKey(const ValueKey(Cible.jauge)));
    await t.enterText(find.byType(TextFormField).first, '150');
    await tap(t, find.text('Valider'));
    expect(find.textContaining('doit dépasser'), findsOneWidget);
    expect(eau.bas, 40);
    await tap(t, find.text('Par défaut'));
    await t.enterText(find.byType(TextFormField).first, '50,5');
    await tap(t, find.text('Stats'));
    for (final n in ['Minimum', 'Moyenne', 'Maximum']) {
      await tap(t, find.text(n).first);
    }
    expect(eau.stats, isFalse);
    await tap(t, find.text('Valider'));
    expect(eau.min && eau.moy && eau.max, isTrue);
    expect(eau.rendu, Rendu.barre);
    expect(eau.alertes.cible, Cible.jauge);
    expect(eau.bas, 50.5);
    expect(eau.haut, 120);
    await tap(t, find.text('Terminer'));
    expect(find.byTooltip('Régler Temp. d’eau'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Vue compacte puis paysage en cours de réglage, aucun seuil, ajout et éclairage', (
    t,
  ) async {
    await ouvrir(t, taille: const Size(320, 690));
    await tap(t, find.text('Alertes'));
    await tap(t, find.text('Supprimer le seuil'));
    expect(find.text('Couleur fixe'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
    await tap(t, find.text('Ajouter un seuil'));
    await tap(t, find.text('Continu'));
    await tap(t, find.text('Aperçu 2 s'));
    t.view.physicalSize = const Size(690, 320);
    await t.pump();
    expect(find.byType(Slider), findsOneWidget);
    await tap(t, find.byType(Switch));
    expect(find.text('Rappel'), findsOneWidget);
    await tap(t, find.text('Valider'));
    final seuil = t
        .widget<Affichage>(find.byType(Affichage))
        .pages[0]
        .grille
        .cases
        .first
        .bloc
        .alertes
        .seuils
        .single;
    expect(seuil.bip, isTrue);
    expect(seuil.flash, Flash.continu);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Réécoute du même son sans armer le bip, choix personnel et rappel', (t) async {
    final b = Bloc(Mesure.eau);
    final sons = <Son>[];
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Editeur(
            bloc: b,
            profil: Profil.gt86,
            grille: null,
            fermer: () {},
            apercu: (_) => const SizedBox(),
            jouer: (son) async {
              sons.add(son);
            },
          ),
        ),
      ),
    );
    await tap(t, find.text('Alertes'));
    for (int i = 0; i < 2; i++) {
      await tap(t, find.byKey(const ValueKey(Son.alerte)));
    }
    expect(sons, [Son.alerte, Son.alerte]);
    expect(t.widget<Switch>(find.byType(Switch)).value, isFalse);
    await tap(t, find.byType(Switch));
    await tap(t, find.byKey(const ValueKey('rappel')));
    await tap(t, find.text('Toutes les 30 s').last);
    await tap(t, find.byKey(const ValueKey('nom')));
    await tap(t, find.text('Personnalisé…').last);
    await t.enterText(find.byKey(const ValueKey('libre')), 'Eau chaude');
    await tap(t, find.text('Valider'));
    final s = b.alertes.seuils.single;
    expect(s.nom, 'Eau chaude');
    expect(s.son, Son.alerte);
    expect(s.bip, isTrue);
    expect(s.rappel, 30);
  });

  testWidgets('Retirer, ajouter et redimensionner une tuile sans écraser ses voisines', (t) async {
    await ouvrir(t);
    final g = t.widget<Affichage>(find.byType(Affichage)).pages[0].grille;
    final voisines = g.cases.skip(1).map((c) => c.bloc).toList();
    await tap(t, find.text('Retirer'));
    expect(g.cases.length, 3);
    await tap(t, find.text('Ajouter'));
    await tap(t, find.text('Ajouter'));
    expect(g.cases.length, 4);
    expect(g.cases.last.taille, (1, 2));
    await tap(t, find.byTooltip('Régler Temp. d’eau'));
    await tap(t, find.byKey(const ValueKey('tailles')));
    await tap(t, find.text('2 × 2').last);
    await tap(t, find.text('Valider'));
    expect(g.cases.last.taille, (2, 2));
    expect(g.cases.take(3).map((c) => c.bloc), orderedEquals(voisines));
    await tap(t, find.text('Ajouter'));
    expect(find.textContaining('Grille pleine'), findsOneWidget);
    expect(g.cases.length, 4);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Sport en paysage, rampe et deux auxiliaires modifiables', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(860, 410);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(const RevTrack());
    await tap(t, find.text('Sport'));
    await tap(t, find.text('Modifier'));
    for (final titre in ['Vitesse', 'Charge', 'Régime']) {
      await tap(t, find.byTooltip('Régler $titre'));
      expect(find.text('Régler l’indicateur'), findsOneWidget);
      await tap(t, find.text('Annuler'));
    }
    await tap(t, find.text('Page'));
    await tap(t, find.widgetWithText(CheckedPopupMenuItem<int>, 'Grille 8 × 4'));
    expect(t.widget<Affichage>(find.byType(Affichage)).pages[1].grille.lignes, 8);
    await tap(t, find.text('Terminer'));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
