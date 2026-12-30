import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:revtrack_obd/diagnostic.dart';
import 'package:revtrack_obd/main.dart';
import 'package:revtrack_obd/mesures.dart';
import 'package:revtrack_obd/releves.dart';
import 'package:revtrack_obd/theme.dart';

void main() {
  test('Fonds, bleu et contraste des quatre zones', () {
    for (final mode in Brightness.values) {
      final theme = themeRevTrack(mode);
      final palette = theme.colorScheme;
      final teintes = ZoneHuile.values.map((z) => couleurHuile(z, palette)).toSet();
      expect(teintes.length, 4);
      expect(
        couleurHuile(zoneHuile(98), palette),
        mode == Brightness.dark ? bleuLumineux : bleuCobalt,
      );
      expect(
        theme.scaffoldBackgroundColor,
        mode == Brightness.dark ? const Color(0xFF0D1015) : const Color(0xFFF5F7F9),
      );
      for (final teinte in teintes) {
        final a = teinte.computeLuminance() + 0.05;
        final b = theme.scaffoldBackgroundColor.computeLuminance() + 0.05;
        expect(a > b ? a / b : b / a, greaterThan(4.5));
      }
    }
  });

  test('Seuils, données absentes et AFR équivalent essence', () {
    expect(zoneHuile(null), isNull);
    expect(zoneHuile(double.nan), isNull);
    expect(zoneHuile(84.9), ZoneHuile.froide);
    expect(zoneHuile(85), ZoneHuile.normale);
    expect(zoneHuile(104.9), ZoneHuile.normale);
    expect(zoneHuile(105), ZoneHuile.orange);
    expect(zoneHuile(114.9), ZoneHuile.orange);
    expect(zoneHuile(115), ZoneHuile.rouge);
    expect(afrEssence(1), closeTo(14.7, 0.001));
    expect(Bilan.calculer([]), isNull);
    final b = Bilan.calculer([85, 95, 105, double.nan])!;
    expect([b.min, b.moyenne, b.max], [85, 95, 105]);
  });

  test('Les données hors ligne sont absentes', () {
    final donnees = Telemetrie()..actualiser();
    expect(donnees.valeurs[Mesure.huile], isNotNull);
    donnees.changerSource(false);
    donnees.actualiser();
    expect(donnees.valeurs, isEmpty);
    expect(donnees.series, isEmpty);
  });

  test('Le relevé commence et finit seulement sur demande', () {
    final carnet = Releves();
    final exemple = simuler(0);
    expect(carnet.cours, isNull);
    carnet.demarrer(exemple);
    carnet.cours!.ajouter(simuler(1));
    carnet.arreter();
    expect(carnet.cours, isNull);
    expect(carnet.historique.single.points.length, 2);
    expect(carnet.historique.single.csv(), contains('Simulation;Toyota GT86'));
  });

  test('Rapport vérifié puis confirmation pour une seule lecture', () {
    final moteur = MoteurDemo();
    final source = moteur.lire();
    bool tentative(bool accord, bool autorise) =>
        moteur.simulerEffacement(source, confirme: accord, autorise: autorise);
    expect(tentative(true, true), isFalse);
    expect(moteur.archiver(source), isTrue);
    expect(moteur.archiver(source), isTrue);
    expect(moteur.rapports.length, 1);
    expect(tentative(false, true), isFalse);
    expect(tentative(true, false), isFalse);
    expect(moteur.voyant, isTrue);
    expect(tentative(true, true), isTrue);
    expect(tentative(true, true), isFalse);
    final rapport = moteur.rapports.values.single;
    expect(rapport.origine.code, 'P0351');
    expect(rapport.verification!.code, isNull);
    expect(moteur.voyant, isFalse);
  });

  test('Une lecture périmée ne peut pas être effacée', () {
    final moteur = MoteurDemo();
    final avant = moteur.lire();
    moteur.archiver(avant);
    moteur.invalider();
    moteur.lire();
    expect(moteur.simulerEffacement(avant, confirme: true, autorise: true), isFalse);
    expect(moteur.voyant, isTrue);
  });

  testWidgets('Route en portrait et paysage, édition verrouillée', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    t.view.physicalSize = const Size(412, 892);
    await t.pumpWidget(const RevTrack());
    for (final s in [
      'Route',
      'Sport',
      'Perso',
      'Affichage',
      'Relevés',
      'Véhicule',
      'Réglages',
      'Moteur',
      'Min.',
      'Moy.',
      'Max.',
      'Huile moteur',
      'Admission',
      'Régime',
      'Vitesse',
      'Temp. d’eau',
    ]) {
      expect(find.text(s), findsOneWidget);
    }
    Offset position(String nom) => t.getCenter(find.text(nom));
    expect(position('Huile moteur').dy, lessThan(position('Temp. d’eau').dy));
    t.view.physicalSize = const Size(892, 412);
    await t.pump();
    expect(position('Huile moteur').dx, lessThan(position('Temp. d’eau').dx));
    expect(find.byTooltip('Régler Huile moteur'), findsNothing);
    await t.tap(find.text('Modifier'));
    await t.pump();
    expect(find.byTooltip('Régler Huile moteur'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('La vue Sport survit au changement d’onglet', (t) async {
    await t.pumpWidget(const RevTrack());
    Future<void> tap(String nom) async {
      await t.tap(find.text(nom));
      await t.pump();
      await t.pump(const Duration(milliseconds: 320));
    }

    await tap('Sport');
    expect(find.text('Charge'), findsOneWidget);
    expect(find.text('Démarrer le relevé'), findsNothing);
    await tap('Relevés');
    await tap('Démarrer le relevé');
    await tap('Affichage');
    expect(find.text('Charge'), findsOneWidget);
    expect(find.text('Arrêter et conserver'), findsNothing);
    await tap('Relevés');
    await tap('Arrêter et conserver');
    expect(find.text('Copier le CSV'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
