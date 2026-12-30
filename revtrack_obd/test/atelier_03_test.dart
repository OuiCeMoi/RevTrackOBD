import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:revtrack_obd/affichage.dart';
import 'package:revtrack_obd/main.dart';
import 'package:revtrack_obd/mesures.dart';
import 'package:revtrack_obd/releves.dart';
import 'package:revtrack_obd/sons.dart';

class Memoire extends Stockage {
  EtatLocal? dernier;
  int lectures = 0;
  final attente = Completer<EtatLocal>();
  @override
  Future<EtatLocal> charger() {
    lectures++;
    return attente.future;
  }

  @override
  Future<bool> sauver(EtatLocal e) async {
    dernier = EtatLocal.importer(jsonDecode(jsonEncode(e.exporter())));
    return true;
  }
}

void main() {
  test('Les catégories et les mesures sont limitées au profil, y compris le turbo', () {
    for (final p in [Profil.gt86, Profil.brz, Profil.standard, Profil.local('Toyota', '2011')]) {
      expect(p.rechercher('turbo'), isEmpty);
      expect(p.categories, isNot(contains(Categorie.pression)));
      expect(p.filtrer(simuler(1, avecTurbo: true)), isNot(contains(Mesure.turbo)));
    }
    expect(Profil.turbo.rechercher('boost', categorie: Categorie.pression), [Mesure.turbo]);
    expect(Profil.turbo.rechercher('rpm', categorie: Categorie.pression), isEmpty);
    expect(Profil.gt86.rechercher('', categorie: Categorie.temperatures), [
      Mesure.huile,
      Mesure.eau,
      Mesure.admission,
    ]);
  });

  test('Chaque mesure proposée est traçable et exportable pour son profil', () {
    for (final p in [...Profil.values, Profil.local('Autre', '')]) {
      final tele = Telemetrie()
        ..profil = p
        ..actualiser();
      final r = Releves(p);
      r.choix
        ..clear()
        ..addAll(p.rechercher(''));
      r.demarrer(tele.valeurs);
      final s = r.cours!;
      expect(s.points.first.keys, unorderedEquals(p.mesures));
      s.ajouter({});
      for (final m in p.mesures) {
        expect(s.csv().split('\n').first, contains(m.nom));
      }
      expect(s.csv().split('\n').last.split(';').skip(4).every((v) => v.isEmpty), isTrue);
      expect(s.points.last, isEmpty);
    }
  });

  test('Stockage local réel, relance, réglages, garage, courbes et diagnostic', () async {
    final dossier = await Directory.systemTemp.createTemp('revtrack-');
    addTearDown(() => dossier.delete(recursive: true));
    Stockage ouvrir() => Stockage(dossier: () async => dossier);
    final disque = ouvrir();
    final e = await disque.charger();
    final p = Profil.local('Toyota essai', '2018');
    e.garage[p] = Garage(p)..vue = Vue.sport;
    e
      ..mode = ThemeMode.light
      ..accent = 2
      ..simulation = false
      ..profil = p;
    final g = e.garage[Profil.gt86]!;
    g.vue = Vue.perso;
    g.perso.grilles.add(Grille(g.profil)..lignes = 8);
    g.perso.active = 1;
    final route = g.pages.first.grille;
    route.grand
      ..bas = 35
      ..haut = 145
      ..max = false;
    route.grand.alertes.seuils.last
      ..nom = 'Huile haute'
      ..bip = true
      ..son = Son.alarme
      ..rappel = 30
      ..flash = Flash.bref
      ..cran = 4;
    expect(route.changerFormat(8, Profil.gt86), isTrue);
    final original = route.grand;
    expect(route.cases.any((c) => identical(c.bloc, original)), isTrue);
    g.carnet.choix
      ..clear()
      ..addAll(Profil.gt86.mesures);
    g.carnet.demarrer(simuler(2));
    g.carnet.cours!
      ..ajouter({})
      ..ajouter(simuler(4));
    g.carnet.arreter();
    final l = g.moteur.lire();
    g.moteur.archiver(l);
    g.moteur.simulerEffacement(l, confirme: true, autorise: true);
    e.garage[p]!.carnet.demarrer(simuler(1));
    expect(await disque.sauver(e), isTrue);
    final lu = await ouvrir().charger();
    expect(lu.exporter(), equals(e.exporter()));
    expect(lu.profil.titre, 'Toyota essai 2018');
    expect(lu.garage[lu.profil]!.carnet.cours, isNull);
    final restored = lu.garage[Profil.gt86]!;
    final r = restored.pages.first.grille;
    expect(r.cases.any((c) => identical(c.bloc, r.grand)), isTrue);
    expect(r.changerFormat(4, Profil.gt86), isTrue);
    expect(r.grand.alertes.seuils.last.rappel, 30);
    expect(restored.carnet.historique.single.csv(), g.carnet.historique.single.csv());
    expect(restored.moteur.rapports.values.single.verification, isNotNull);
    expect(restored.moteur.lecture, isNull);
  });
  test('Écritures rapprochées et deux sessions avec le même horodatage', () async {
    final d = await Directory.systemTemp.createTemp('revtrack-test-');
    addTearDown(() => d.delete(recursive: true));
    final st = Stockage(dossier: () async => d);
    final e = EtatLocal();
    final r = e.garage[Profil.gt86]!.carnet;
    for (final t in [1.0, 12.0]) {
      r.historique.add(
        Session([Mesure.regime], Profil.gt86, date: DateTime(2026, 1, 1))..ajouter(simuler(t)),
      );
    }
    final a = st.sauver(e);
    e.accent = 1;
    final b = st.sauver(e);
    expect(await a, isTrue);
    expect(await b, isTrue);
    final lu = await st.charger();
    expect(lu.exporter(), equals(e.exporter()));
    expect(d.listSync(recursive: true).whereType<File>().length, 3);
  });
  test('Ne pas écraser les données corrompues ni une version inconnue', () async {
    final d = await Directory.systemTemp.createTemp('revtrack-test-');
    addTearDown(() => d.delete(recursive: true));
    final st = Stockage(dossier: () async => d);
    expect(await st.sauver(EtatLocal()), isTrue);
    final f = File('${d.path}/revtrack/garage.json');
    await f.writeAsString('{"version":99}');
    await expectLater(st.charger(), throwsFormatException);
    expect(await f.readAsString(), '{"version":99}');
  });

  testWidgets('Logo pendant 1,5 s minimum même après rotation, un seul chargement', (t) async {
    final m = Memoire()..attente.complete(EtatLocal()..profil = Profil.brz);
    await t.pumpWidget(Demarrage(m));
    await t.pump(const Duration(milliseconds: 750));
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetDevicePixelRatio);
    t.view.physicalSize = const Size(440, 892);
    addTearDown(t.view.resetPhysicalSize);
    await t.pump(const Duration(milliseconds: 749));
    expect(find.text('RevTrack OBD'), findsOneWidget);
    expect(find.byType(Tableau), findsNothing);
    await t.pump(const Duration(milliseconds: 1));
    expect(find.text('Subaru BRZ'), findsOneWidget);
    expect(m.lectures, 1);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('La barre de navigation reste contenue en fenêtre étroite', (t) async {
    t.view.devicePixelRatio = 3;
    t.view.physicalSize = const Size(440, 892);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(const RevTrack());
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Une lecture lente ne provoque aucune ouverture par défaut', (t) async {
    final m = Memoire();
    await t.pumpWidget(Demarrage(m));
    await t.pump(const Duration(seconds: 3));
    expect(find.byType(EcranOuverture), findsOneWidget);
    m.attente.complete(EtatLocal()..simulation = false);
    await t.pump();
    await t.pump();
    expect(find.byType(Tableau), findsOneWidget);
    await t.tap(find.text('Modifier'));
    await t.pump();
    expect(find.text('Ajouter'), findsNothing);
    expect(find.byTooltip('Régler Huile moteur'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Changer de catégorie conserve les cases et la sélection sauvegardée', (t) async {
    final m = Memoire();
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(400, 850);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(RevTrack(initial: EtatLocal()..profil = Profil.turbo, stockage: m));
    Future<void> tap(String nom) async {
      await t.tap(find.text(nom).last);
      await t.pump();
      await t.pump(const Duration(milliseconds: 450));
    }

    await tap('Relevés');
    await tap('Toutes les catégories');
    await tap('Pressions');
    expect(find.byType(CheckboxListTile), findsOneWidget);
    await tap('Pression turbo');
    expect(
      m.dernier!.garage[Profil.turbo]!.carnet.choix,
      containsAll([Mesure.turbo, Mesure.eau, Mesure.admission]),
    );
    await tap('Démarrer le relevé');
    await tap('Arrêter et conserver');
    expect(
      m.dernier!.garage[Profil.turbo]!.carnet.historique.single.csv(),
      contains('Pression turbo'),
    );
    await t.pumpWidget(const SizedBox.shrink());
  });
}
