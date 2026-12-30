import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:revtrack_obd/affichage.dart';
import 'package:revtrack_obd/main.dart';
import 'package:revtrack_obd/mesures.dart';
import 'package:revtrack_obd/releves.dart';

void main() {
  test('Catalogue commun, abréviations, accents, filtre du véhicule', () {
    expect(Profil.gt86.rechercher('Température d’huile'), [Mesure.huile]);
    expect(Profil.gt86.rechercher('rpm'), [Mesure.regime]);
    expect(Profil.gt86.rechercher('IAT'), [Mesure.admission]);
    expect(Profil.gt86.rechercher('°C').length, 3);
    expect(Profil.standard.rechercher('huile'), isEmpty);
    expect(Profil.standard.rechercher('afr'), isEmpty);
    expect(Profil.gt86.rechercher('rapport'), isEmpty);
    expect(simuler(12).keys, unorderedEquals(Profil.gt86.mesures));
    for (final p in [...Profil.values, Profil.local('Autre', '2010')]) {
      final g = Garage(p);
      for (final d in g.pages) {
        for (final b in [d.grille.grand, ...d.auxiliaires, ...d.grille.cases.map((e) => e.bloc)]) {
          expect(p.mesures, contains(b.mesure));
        }
      }
    }
  });
  test(
    'Sans lambda valide, aucun AFR équivalent. Une mesure valide hors cadran reste disponible.',
    () {
      for (final v in [double.nan, double.infinity, -1.0, 0.0]) {
        final e = Profil.gt86.filtrer({Mesure.lambda: v, Mesure.afr: 14.7, Mesure.huile: 135});
        expect(e, {Mesure.huile: 135});
      }
      expect(Profil.gt86.filtrer({Mesure.afr: 14.7}), isEmpty);
      expect(
        Profil.gt86.filtrer({Mesure.lambda: .8, Mesure.afr: 99})[Mesure.afr],
        closeTo(11.76, .001),
      );
      final r = Releves(Profil.standard);
      r.choix.add(Mesure.huile);
      r.demarrer(simuler(0));
      expect(r.cours, isNull);
    },
  );
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
  }

  Future<void> ouvrir(WidgetTester t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(412, 892);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(const RevTrack());
  }

  testWidgets('Trouver une mesure et valider le bloc, filtrer sans perdre les choix du relevé', (
    t,
  ) async {
    await ouvrir(t);
    await tap(t, find.text('Modifier'));
    await tap(t, find.byTooltip('Régler Temp. d’eau'));
    await tap(t, find.byKey(const ValueKey('mesure')));
    await t.enterText(find.byType(TextField).last, 'rpm');
    await t.pump();
    await tap(t, find.byKey(const ValueKey(Mesure.regime)));
    await tap(t, find.text('Valider'));
    expect(
      t.widget<Affichage>(find.byType(Affichage)).pages[0].grille.cases.first.bloc.mesure,
      Mesure.regime,
    );
    await tap(t, find.text('Terminer'));
    await tap(t, find.text('Relevés'));
    await t.enterText(find.byType(TextField), 'rpm');
    await t.pump();
    await tap(t, find.text('Régime'));
    final c = t.widget<PageReleves>(find.byType(PageReleves)).carnet;
    expect(c.choix, containsAll([Mesure.eau, Mesure.huile, Mesure.admission, Mesure.regime]));
    await tap(t, find.byTooltip('Effacer la recherche'));
    expect(c.choix.length, 4);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Ajouter une voiture locale, filtrer et retrouver la GT86', (t) async {
    await ouvrir(t);
    final pages = t.widget<Affichage>(find.byType(Affichage)).pages;
    await tap(t, find.text('Véhicule'));
    await tap(t, find.text('Changer de véhicule'));
    await tap(t, find.text('Ajouter un véhicule'));
    await t.enterText(find.byKey(const ValueKey('modele')), 'Mazda MX-5');
    await t.enterText(find.byKey(const ValueKey('annee')), '2017');
    await tap(t, find.text('Ajouter'));
    await t.pump(const Duration(milliseconds: 500));
    await tap(t, find.text('Affichage'));
    final e = t.widget<Affichage>(find.byType(Affichage));
    expect(e.profil.titre, 'Mazda MX-5 2017');
    expect(e.donnees.valeurs.keys, unorderedEquals(Profil.standard.mesures));
    expect(e.pages, isNot(same(pages)));
    await tap(t, find.text('Véhicule'));
    await tap(t, find.text('Changer de véhicule'));
    await tap(t, find.text('Toyota GT86'));
    await tap(t, find.text('Affichage'));
    expect(t.widget<Affichage>(find.byType(Affichage)).pages, same(pages));
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Couper la simulation retire les mesures et empêche le départ du relevé', (t) async {
    await ouvrir(t);
    await tap(t, find.text('Réglages'));
    await tap(t, find.text('Simulation des données'));
    await tap(t, find.text('Affichage'));
    final donnees = t.widget<Affichage>(find.byType(Affichage)).donnees;
    expect(donnees.valeurs, isEmpty);
    await tap(t, find.text('Relevés'));
    await tap(t, find.text('Démarrer le relevé'));
    expect(t.widget<PageReleves>(find.byType(PageReleves)).carnet.cours, isNull);
    expect(find.text('Hors ligne · Aucun flux de données'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
