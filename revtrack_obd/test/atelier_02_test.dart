import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revtrack_obd/affichage.dart';
import 'package:revtrack_obd/main.dart';
import 'package:revtrack_obd/mesures.dart';
import 'package:revtrack_obd/retours.dart';

void main() {
  test('Un profil générique ne propose que ses cinq mesures', () {
    final standard = Garage(Profil.standard);
    expect(standard.carnet.groupes.containsKey('Mélange'), isFalse);
    expect(standard.carnet.choix, {Mesure.eau, Mesure.admission});
    expect(
      standard.carnet.groupes.values.expand((e) => e).every(Profil.standard.mesures.contains),
      isTrue,
    );
    final brz = Garage(Profil.brz);
    brz.carnet.demarrer(simuler(1));
    expect(brz.carnet.cours!.csv(), contains('Subaru BRZ 2013'));
    final lecture = brz.moteur.lire();
    expect(lecture.vehicule, 'Subaru BRZ 2013');
    expect(brz.moteur.archiver(lecture), isTrue);
    expect(standard.moteur.rapports, isEmpty);
    expect(standard.carnet.cours, isNull);
  });
  test('Retour sans signature ou profil par défaut', () {
    final b = Brouillon()..message = 'Mon idée';
    expect(b.texte(), 'RevTrack OBD · $versionAtelier\nAjout\n\nMon idée');
    b
      ..pseudo = 'G'
      ..joint = Profil.brz;
    expect(b.texte(), contains('Subaru BRZ'));
    expect(b.texte(), endsWith('— G'));
    expect(sujets.length, 6);
  });
  test('Aucun chevauchement ni suppression lors des changements de format', () {
    final g = Grille(Profil.gt86, exemple: true);
    final a = g.cases.first.bloc;
    expect(g.organiser(4), isFalse);
    expect(g.lignes, 6);
    // Il y a assez de cases, mais une barre 3 × 1 et deux barres de
    // pleine largeur ne tiennent pas dans les quatre rangées restantes.
    expect(g.organiser(8, cible: a, taille: (4, 4)), isFalse);
    expect(g.lignes, 6);
    expect(g.organiser(8, cible: a, taille: (2, 2)), isTrue);
    expect(g.cases.length, 6);
    expect(g.organiser(4), isFalse);
    expect(g.lignes, 8);
    final utilises = <(int, int)>{};
    for (final c in g.cases) {
      for (int y = c.y; y < c.y + c.h; y++) {
        for (int x = c.x; x < c.x + c.w; x++) {
          expect(y, inInclusiveRange(0, 7));
          expect(x, inInclusiveRange(0, 3));
          expect(utilises.add((x, y)), isTrue);
        }
      }
    }
    expect(g.deplacer(a, 3, 0), isFalse);
    final vide = Grille(Profil.gt86);
    expect(vide.organiser(4, cible: a, taille: (2, 2)), isTrue);
    expect(vide.deplacer(a, 1, 1), isTrue);
    expect(vide.cases.single.x, 1);
  });
  test('Seuils triés, décimales, bloc indépendant, doublons et absence de signal', () {
    final a = Alertes.initiales(Mesure.huile);
    final b = a.copie();
    b.seuils.add(Seuil('94,5', 'Essai', Encre.menthe));
    expect(b.valider(), isTrue);
    expect(b.actif(94.5)!.nom, 'Essai');
    expect(b.actif(null), isNull);
    expect(b.actif(115)!.nom, 'Alarme');
    expect(a.actif(94.5)!.nom, 'Indicateur');
    b.seuils.add(Seuil('94.5', 'Autre', Encre.rouge));
    expect(b.valider(), isFalse);
    b.seuils.clear();
    expect(b.valider(), isTrue);
    expect(b.actif(200), isNull);
  });

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.tap(f);
    await t.pump();
    await t.pump(const Duration(milliseconds: 450));
  }

  Future<void> ouvrir(WidgetTester t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(480, 982);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(const RevTrack());
  }

  testWidgets('Choisir un profil, filtrer les mesures et verrouiller pendant un relevé', (t) async {
    await ouvrir(t);
    await tap(t, find.text('Véhicule'));
    await tap(t, find.text('Changer de véhicule'));
    await tap(t, find.text('OBD standard'));
    expect(find.text('5 mesures simulées'), findsOneWidget);
    await tap(t, find.text('Affichage'));
    expect(find.text('Huile moteur'), findsNothing);
    await tap(t, find.text('Relevés'));
    expect(find.text('Mélange'), findsNothing);
    await tap(t, find.text('Démarrer le relevé'));
    await tap(t, find.text('Véhicule'));
    expect(find.textContaining('Arrête le relevé pour changer de véhicule'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Notes hors ligne et brouillon au retour dans le formulaire', (t) async {
    await ouvrir(t);
    await tap(t, find.text('Réglages'));
    await tap(t, find.text('Historique des mises à jour'));
    await t.scrollUntilVisible(
      find.textContaining('28 décembre 2026'),
      300,
      scrollable: find
          .descendant(of: find.byType(Journal), matching: find.byType(Scrollable))
          .first,
    );
    expect(find.textContaining('28 décembre 2026'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.text('Faire un retour'));
    await tap(t, find.text('Bug'));
    await t.enterText(find.byType(TextFormField).first, 'Affichage à vérifier');
    await t.pump();
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.text('Faire un retour'));
    expect(find.text('Affichage à vérifier'), findsOneWidget);
    expect(find.text(sujets['Bug']!), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Pages Perso, rotation et formats du tableau de bord', (t) async {
    await ouvrir(t);
    await tap(t, find.text('Perso'));
    await tap(t, find.text('Modifier'));
    await tap(t, find.byTooltip('Réglages de la page'));
    await tap(t, find.text('Nouvelle page'));
    final pages = t.widget<Affichage>(find.byType(Affichage)).perso;
    expect(pages.grilles.length, 2);
    await tap(t, find.byTooltip('Réglages de la page'));
    await tap(t, find.widgetWithText(CheckedPopupMenuItem<int>, 'Cadran + 4 × 4'));
    expect(pages.grille.lignes, 4);
    await tap(t, find.text('Ajouter'));
    await tap(t, find.text('Ajouter'));
    expect(pages.grille.cases.length, 1);
    await tap(t, find.text('Terminer'));
    for (final taille in const [
      Size(330, 690),
      Size(690, 330),
      Size(412, 892),
      Size(980, 435),
      Size(480, 982),
    ]) {
      t.view.physicalSize = taille;
      await t.pump();
      for (final mode in ['Route', 'Sport', 'Perso']) {
        await tap(t, find.text(mode));
        expect(t.takeException(), isNull);
      }
    }
    expect(pages.active, 1);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Édition des seuils depuis la roue crantée puis annulation', (t) async {
    await ouvrir(t);
    await tap(t, find.text('Modifier'));
    await tap(t, find.byTooltip('Régler Huile moteur'));
    await tap(t, find.text('Alertes'));
    await tap(t, find.text('115 °C').last);
    await tap(t, find.text('Supprimer le seuil'));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(
      t.widget<Affichage>(find.byType(Affichage)).pages[0].principal!.alertes.seuils.length,
      3,
    );
    await t.pumpWidget(const SizedBox.shrink());
  });
}
