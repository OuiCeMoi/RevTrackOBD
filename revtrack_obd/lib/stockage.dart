part of 'main.dart';

typedef Objet = Map<String, dynamic>;

/// État durable. La liaison, le flux courant et l'éditeur restent temporaires.
class EtatLocal {
  ThemeMode mode = ThemeMode.dark;
  int accent = 0;
  bool simulation = true;
  final garage = {for (final p in Profil.values) p: Garage(p)};
  Profil profil = Profil.gt86;

  Objet exporter({bool inclureTraces = true}) => {
    'version': 1,
    'mode': mode.name,
    'accent': accent,
    'simulation': simulation,
    'vehicule': identifiant(profil),
    'garage': [for (final g in garage.values) _voiture(g, inclureTraces)],
  };

  static String identifiant(Profil p) {
    if (p == Profil.gt86) return 'gt86';
    if (p == Profil.brz) return 'brz';
    if (p == Profil.standard) return 'standard';
    if (p == Profil.turbo) return 'demo-turbo';
    return 'local:${p.titre}';
  }

  static EtatLocal importer(Objet o) {
    _verifier(o['version'] == 1);
    final e = EtatLocal()
      ..mode = ThemeMode.values.byName(o['mode'])
      ..accent = o['accent']
      ..simulation = o['simulation'];
    _verifier(e.accent >= 0 && e.accent < 3);
    final ids = <String>{};
    for (final Objet a in o['garage']) {
      final id = a['id'] as String;
      _verifier(ids.add(id));
      final p =
          Profil.values.where((v) => identifiant(v) == id).firstOrNull ??
          Profil.local(a['nom'], a['annee']);
      _verifier(id == identifiant(p));
      final g = Garage(p)..vue = Vue.values.byName(a['vue']);
      e.garage[p] = g;
      if (id == o['vehicule']) e.profil = p;
      final pages = a['pages'] as List;
      _verifier(pages.length == 2);
      for (final (i, d) in g.pages.indexed) {
        _restaurerGrille(d.grille, pages[i], p);
      }
      g.perso.grilles.clear();
      for (final Objet item in a['perso']) {
        final grille = Grille(p);
        _restaurerGrille(grille, item, p);
        g.perso.grilles.add(grille);
      }
      g.perso.active = a['active'];
      _verifier(g.perso.active >= 0 && g.perso.active < g.perso.grilles.length);
      g.carnet.choix
        ..clear()
        ..addAll(_mesures(a['choix'], p));
      for (final Objet r in a['rapports']) {
        final l = Lecture(r['voyant'], p.titre, horodatage: DateTime.parse(r['date']));
        final rapport = Rapport(l);
        if (r['controle'] != null) {
          rapport.verification = Lecture(false, p.titre, horodatage: DateTime.parse(r['controle']));
        }
        g.moteur.rapports[l] = rapport;
      }
      g.moteur.voyant = a['voyant'];
      for (final Objet releve in a['releves']) {
        final choix = _mesures(releve['choix'], p);
        _verifier(choix.isNotEmpty);
        final s = Session(choix, p, date: DateTime.parse(releve['date']))
          ..fichier = releve['fichier'];
        for (final List ligne in releve['points']) {
          _verifier(ligne.length == choix.length + 1);
          s.temps.add((ligne.first as num).toDouble());
          s.points.add({
            for (final (i, m) in choix.indexed)
              if (ligne[i + 1] != null) m: (ligne[i + 1] as num).toDouble(),
          });
        }
        _verifier(s.temps.isNotEmpty);
        g.carnet.historique.add(s);
      }
    }
    _verifier(ids.contains(o['vehicule']));
    return e;
  }
}

void _verifier(bool valide) {
  if (!valide) throw const FormatException('Sauvegarde incompatible ou incomplète.');
}

List<Mesure> _mesures(List a, Profil p) => [for (final String nom in a) p.mesures.byName(nom)];

Objet _voiture(Garage g, bool inclureTraces) => {
  'id': EtatLocal.identifiant(g.profil),
  'nom': g.profil.nom,
  'annee': g.profil.annee,
  'vue': g.vue.name,
  'pages': [for (final d in g.pages) _grille(d.grille)],
  'perso': g.perso.grilles.map(_grille).toList(),
  'active': g.perso.active,
  'choix': [for (final m in g.carnet.choix) m.name],
  'voyant': g.moteur.voyant,
  'rapports': [
    for (final r in g.moteur.rapports.values)
      {
        'voyant': r.origine.voyant,
        'date': r.origine.date.toIso8601String(),
        'controle': r.verification?.date.toIso8601String(),
      },
  ],
  'releves': [
    for (final s in g.carnet.historique)
      {
        'date': s.debut.toIso8601String(),
        'choix': [for (final m in s.choix) m.name],
        'fichier': s.fichier,
        if (inclureTraces) 'points': _points(s),
      },
  ],
};

List<List<num?>> _points(Session s) => [
  for (final (i, t) in s.temps.indexed) [t, for (final m in s.choix) s.points[i][m]],
];

Objet _bloc(Bloc b) => {
  'mesure': b.mesure.name,
  'rendu': b.rendu.name,
  'min': b.min,
  'moy': b.moy,
  'max': b.max,
  'bas': b.bas,
  'haut': b.haut,
  'base': b.alertes.base.name,
  'cible': b.alertes.cible.name,
  'seuils': [
    for (final s in b.alertes.seuils)
      {
        'texte': s.texte,
        'nom': s.nom,
        'encre': s.encre.name,
        'flash': s.flash.name,
        'cran': s.cran,
        'bip': s.bip,
        'son': s.son.name,
        'rappel': s.rappel,
      },
  ],
};

// Une même tuile peut servir de grand cadran ou occuper une cellule après
// conversion. Les indices préservent cette identité au redémarrage.
Objet _grille(Grille g) {
  final blocs = {g.grand, ...g.auxiliaires, ...g.cases.map((c) => c.bloc)}.toList();
  return {
    'lignes': g.lignes,
    'conversion': g.dejaConvertie,
    'blocs': blocs.map(_bloc).toList(),
    'aux': g.auxiliaires.map(blocs.indexOf).toList(),
    'cases': [
      for (final c in g.cases) [blocs.indexOf(c.bloc), c.h, c.w, c.x, c.y],
    ],
  };
}

Bloc _lireBloc(Objet o, Profil p) {
  final b =
      Bloc(
          p.mesures.byName(o['mesure']),
          rendu: Rendu.values.byName(o['rendu']),
          min: o['min'],
          moy: o['moy'],
          max: o['max'],
        )
        ..bas = (o['bas'] as num).toDouble()
        ..haut = (o['haut'] as num).toDouble();
  _verifier(b.bas < b.haut && (b.haut - b.bas).isFinite);
  final seuils = <Seuil>[];
  for (final Objet s in o['seuils']) {
    final seuil = Seuil(
      s['texte'],
      s['nom'],
      Encre.values.byName(s['encre']),
      flash: Flash.values.byName(s['flash']),
      cran: s['cran'],
      bip: s['bip'],
      son: Son.values.byName(s['son']),
      rappel: s['rappel'],
    );
    _verifier(seuil.cran >= 0 && seuil.cran < vitesses.length && seuil.rappel >= 0);
    seuils.add(seuil);
  }
  b.alertes = Alertes(
    Encre.values.byName(o['base']),
    seuils,
    cible: Cible.values.byName(o['cible']),
  );
  _verifier(b.alertes.valider());
  return b;
}

void _restaurerGrille(Grille g, Objet o, Profil p) {
  final blocs = [for (final Objet b in o['blocs']) _lireBloc(b, p)];
  g
    ..lignes = o['lignes']
    ..dejaConvertie = o['conversion']
    ..grand = blocs.first;
  _verifier([4, 6, 8].contains(g.lignes));
  g.auxiliaires
    ..clear()
    ..addAll([for (final int i in o['aux']) blocs[i]]);
  g.cases.clear();
  final places = <(int, int)>{};
  for (final List c in o['cases']) {
    final a = Placement(blocs[c[0]], (c[1] as int, c[2] as int), c[3], c[4]);
    _verifier(
      a.w > 0 && a.h > 0 && a.x >= 0 && a.y >= 0 && a.x + a.w <= 4 && a.y + a.h <= g.lignes,
    );
    for (var y = a.y; y < a.y + a.h; y++) {
      for (var x = a.x; x < a.x + a.w; x++) {
        _verifier(places.add((x, y)));
      }
    }
    g.cases.add(a);
  }
}

/// Écrit les relevés terminés une seule fois, à part des petits réglages.
/// Le fichier index n'est remplacé qu'une fois tous les relevés écrits.
class Stockage {
  final Future<Directory> Function() dossier;
  Stockage({this.dossier = getApplicationSupportDirectory});
  Future<void> _file = Future.value();
  final _ecrits = <String>{};
  Future<Directory> _racine() async {
    final d = await dossier();
    return Directory('${d.path}/revtrack').create(recursive: true);
  }

  Future<void> _ecrire(File f, Object objet) async {
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(objet), flush: true);
    await tmp.rename(f.path);
  }

  Future<EtatLocal> charger() async {
    await _file;
    final d = await _racine();
    final index = File('${d.path}/garage.json');
    if (!await index.exists()) return EtatLocal();
    final o = jsonDecode(await index.readAsString()) as Objet;
    _verifier(o['version'] == 1);
    for (final Objet g in o['garage']) {
      for (final Objet r in g['releves']) {
        final id = r['fichier'] as String;
        _verifier(RegExp(r'^trace-[0-9]+-[0-9]+\.json$').hasMatch(id));
        r['points'] = jsonDecode(await File('${d.path}/$id').readAsString());
        _ecrits.add(id);
      }
    }
    return EtatLocal.importer(o);
  }

  // Les petites modifications successives respectent l'ordre des validations.
  Future<bool> sauver(EtatLocal e) {
    final tache = _file
        .then((_) async {
          final d = await _racine();
          // Les fichiers de courbes déjà écrits restent intacts.
          for (final g in e.garage.values.toList()) {
            for (final r in g.carnet.historique.toList()) {
              if (r.fichier != null && _ecrits.contains(r.fichier)) continue;
              final base = 'trace-${r.debut.microsecondsSinceEpoch}';
              var n = 0;
              var id = '$base-$n.json';
              while (await File('${d.path}/$id').exists()) {
                id = '$base-${++n}.json';
              }
              await _ecrire(File('${d.path}/$id'), _points(r));
              _ecrits.add(id);
              r.fichier = id;
            }
          }
          final o = e.exporter(inclureTraces: false);
          // Une autre session a pu être arrêtée pendant une écriture.
          // Elle a sa propre sauvegarde en file d'attente.
          for (final Objet g in o['garage']) {
            (g['releves'] as List).removeWhere((r) => r['fichier'] == null);
          }
          await _ecrire(File('${d.path}/garage.json'), o);
          return true;
        })
        .catchError((Object error) {
          debugPrint('Sauvegarde RevTrack impossible : $error');
          return false;
        });
    _file = tache.then((_) {});
    return tache;
  }
}
