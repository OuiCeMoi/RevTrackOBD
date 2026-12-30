import 'dart:math' as math;

// Les capteurs et les unités sont indépendants des widgets.
enum Categorie {
  temperatures('Températures'),
  moteur('Moteur et vitesse'),
  melange('Mélange et injection'),
  pression('Pressions');

  const Categorie(this.nom);
  final String nom;
}

enum Mesure {
  huile('Huile moteur', '°C', 50, 130),
  eau('Temp. d’eau', '°C', 40, 120),
  admission('Admission', '°C', 0, 80),
  regime('Régime', 'tr/min', 0, 8000),
  vitesse('Vitesse', 'km/h', 0, 200),
  charge('Charge', '%', 0, 100),
  lambda('Lambda', 'λ', 0.6, 1.4),
  afr('AFR éq. essence', '', 9, 21),
  court('Correction CT', '%', -25, 25),
  long('Correction LT', '%', -25, 25),
  turbo('Pression turbo', 'bar', -1, 2);

  Categorie get categorie => switch (this) {
    huile || eau || admission => Categorie.temperatures,
    regime || vitesse || charge => Categorie.moteur,
    lambda || afr || court || long => Categorie.melange,
    turbo => Categorie.pression,
  };

  final String nom, unite;
  final double min, max;
  const Mesure(this.nom, this.unite, this.min, this.max);

  String get synonymes => switch (this) {
    huile => 'huile moteur oil eot temperature lubrifiant',
    eau => 'eau coolant ect liquide de refroidissement ldr temperature',
    admission => 'air iat intake temperature',
    regime => 'rpm tours moteur compte tours',
    vitesse => 'kmh speed vehicule',
    charge => 'load moteur',
    lambda => 'richesse melange sonde oxygen oxygene',
    afr => 'richesse melange ratio air carburant conversion lambda',
    court => 'court terme stft carburant fuel trim',
    turbo => 'suralimentation boost pression relative',
    long => 'long terme ltft carburant fuel trim',
  };
  String get origineDemo => this == Mesure.afr ? 'Calcul · lambda simulé × 14,7' : 'Simulation';
  String format(double? v) {
    if (v == null || !v.isFinite) return '—';
    final decimales = this == Mesure.lambda || this == Mesure.afr || this == Mesure.turbo ? 2 : 0;
    return v.toStringAsFixed(decimales).replaceAll('.', ',');
  }
}

enum ZoneHuile { froide, normale, orange, rouge }

ZoneHuile? zoneHuile(double? degres) {
  if (degres == null || !degres.isFinite) return null;
  if (degres < 85) return ZoneHuile.froide;
  if (degres < 105) return ZoneHuile.normale;
  if (degres < 115) return ZoneHuile.orange;
  return ZoneHuile.rouge;
}

double afrEssence(double lambda) => lambda * 14.7;

typedef Echantillon = Map<Mesure, double>;

// Un signal de démonstration remplace la voiture. Aucune commande Bluetooth.
Echantillon simuler(double secondes, {bool arret = false, bool avecTurbo = false}) {
  double onde(double min, double max, double periode, double phase) {
    final t = secondes * 2 * math.pi / periode;
    final valeur = math.sin(t + phase + 0.24 * math.sin(2.7 * t) + 0.09 * math.sin(5.2 * t));
    return min + (max - min) * (1 + valeur) / 2;
  }

  final lambda = onde(0.6, 1.4, 32, 0);
  return {
    if (avecTurbo) Mesure.turbo: arret ? 0.0 : onde(-0.65, 1.3, 26, -.11),
    Mesure.huile: onde(40, 140, 116, 0.16).roundToDouble(),
    Mesure.eau: onde(40, 120, 98, 0.23).roundToDouble(),
    Mesure.admission: onde(0, 80, 67, -0.36).roundToDouble(),
    Mesure.regime: arret ? 0.0 : (onde(0, 8000, 26, -0.13) / 10).round() * 10.0,
    Mesure.vitesse: arret ? 0.0 : onde(0, 200, 60, -0.16).roundToDouble(),
    Mesure.charge: arret ? 0.0 : onde(0, 100, 24, -0.11).roundToDouble(),
    Mesure.lambda: lambda,
    Mesure.afr: afrEssence(lambda),
    Mesure.court: onde(-25, 25, 26, -0.1).roundToDouble(),
    Mesure.long: onde(-25, 25, 74, 0.07).roundToDouble(),
  };
}

class Bilan {
  final double min, max, moyenne;
  const Bilan(this.min, this.max, this.moyenne);

  static Bilan? calculer(Iterable<double> valeurs) {
    final serie = Serie();
    for (final valeur in valeurs) {
      serie.ajouter(valeur);
    }
    return serie.bilan;
  }
}

// Les chiffres portent sur toute la session. Le tracé miniature garde 15 s.
class Serie {
  int nombre = 0;
  double somme = 0, bas = double.infinity, haut = double.negativeInfinity;
  final points = <double>[];
  void ajouter(double v) {
    if (!v.isFinite) return;
    bas = math.min(bas, v);
    haut = math.max(haut, v);
    somme += v;
    nombre++;
    points.add(v);
    if (points.length > 60) points.removeAt(0);
  }

  Bilan? get bilan => nombre == 0 ? null : Bilan(bas, haut, somme / nombre);
}

class Telemetrie {
  Profil profil = Profil.gt86;
  final horloge = Stopwatch()..start();
  final series = <Mesure, Serie>{};
  Echantillon valeurs = {};
  bool simulation = true;
  bool arret = false;

  void actualiser() {
    if (!simulation) return;
    valeurs = profil.filtrer(
      simuler(horloge.elapsedMilliseconds / 1000, arret: arret, avecTurbo: profil == Profil.turbo),
    );
    for (final e in valeurs.entries) {
      final s = series.putIfAbsent(e.key, Serie.new);
      if (s.nombre == 0) {
        for (var i = 59; i > 0; i--) {
          s.points.add(simuler(-i / 4, avecTurbo: profil == Profil.turbo)[e.key] ?? e.value);
        }
      }
      s.ajouter(e.value);
    }
  }

  void changerSource(bool active) {
    simulation = active;
    arret = false;
    series.clear();
    valeurs = {};
    horloge.reset();
    actualiser();
  }
}

// Catalogue embarqué de démonstration. La compatibilité réelle reste à vérifier.

class Profil {
  final String nom, annee, description;
  final bool generique;
  const Profil._(this.nom, this.annee, this.description, {this.generique = false});
  static const gt86 = Profil._('Toyota GT86', '2012', 'FA20 · BVM6');
  static const brz = Profil._('Subaru BRZ', '2013', 'FA20 · BVM6');
  static const standard = Profil._('OBD standard', '', 'Profil multimarque', generique: true);
  static const turbo = Profil._('Démo turbo', '', 'Capteur simulé', generique: true);
  static const values = [gt86, brz, standard, turbo];

  // Deux voitures identiques peuvent avoir des pages et des relevés distincts.
  Profil.local(this.nom, this.annee) : description = 'OBD standard · Démo', generique = true;
  String get titre => [nom, if (annee.isNotEmpty) annee].join(' ');
  String get detail => [if (annee.isNotEmpty) annee, description].join(' · ');
  // Listes explicites pour le simulateur. Ajouter une mesure au catalogue
  // ne doit jamais la déclarer disponible sur tous les véhicules.
  List<Mesure> get mesures => generique
      ? [
          Mesure.eau,
          Mesure.admission,
          Mesure.regime,
          Mesure.vitesse,
          Mesure.charge,
          if (this == turbo) Mesure.turbo,
        ]
      : const [
          Mesure.huile,
          Mesure.eau,
          Mesure.admission,
          Mesure.regime,
          Mesure.vitesse,
          Mesure.charge,
          Mesure.lambda,
          Mesure.afr,
          Mesure.court,
          Mesure.long,
        ];

  Echantillon filtrer(Echantillon source) {
    final propres = <Mesure, double>{};
    for (final m in mesures) {
      if (m == Mesure.afr) continue;
      final v = source[m];
      if (v != null && v.isFinite && (m != Mesure.lambda || v > 0)) propres[m] = v;
    }
    final lambda = propres[Mesure.lambda];
    if (lambda != null && lambda > 0 && mesures.contains(Mesure.afr)) {
      final resultat = afrEssence(lambda);
      if (resultat.isFinite) propres[Mesure.afr] = resultat;
    }
    return propres;
  }

  List<Categorie> get categories => mesures.map((m) => m.categorie).toSet().toList();

  List<Mesure> rechercher(String saisie, {Categorie? categorie}) {
    final mots = normaliser(saisie)
        .split(' ')
        .where((v) => !const ['de', 'du', 'd', 'la', 'le', 'l'].contains(v));
    return mesures.where((m) {
      if (categorie != null && m.categorie != categorie) return false;
      final texte = normaliser('${m.nom} ${m.unite} ${m.synonymes}');
      return mots.every(texte.contains);
    }).toList();
  }
}

String normaliser(String valeur) => valeur
    .toLowerCase()
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll(RegExp('[àâä]'), 'a')
    .replaceAll(RegExp('[ôö]'), 'o')
    .replaceAll(RegExp('[ûùü]'), 'u')
    .replaceAll(RegExp('[ïî]'), 'i')
    .replaceAll('ç', 'c')
    .replaceAll(RegExp(r"[^a-z0-9λ%°]+"), ' ')
    .trim();
