part of 'affichage.dart';

enum Encre {
  auto('Auto N/B'),
  theme('Thème'),
  bleu('Bleu'),
  froid('Bleu clair'),
  orange('Orange'),
  rouge('Rouge'),
  menthe('Menthe'),
  violet('Violet');

  const Encre(this.nom);
  final String nom;
  Color couleur(ColorScheme p) {
    final nuit = p.brightness == Brightness.dark;
    return switch (this) {
      auto => nuit ? Colors.white : Colors.black,
      theme => p.primary,
      bleu => nuit ? bleuLumineux : bleuCobalt,
      froid => couleurHuile(ZoneHuile.froide, p),
      orange => couleurHuile(ZoneHuile.orange, p),
      rouge => couleurHuile(ZoneHuile.rouge, p),
      menthe => nuit ? const Color(0xff52e5c4) : const Color(0xff00776e),
      violet => nuit ? const Color(0xffc4a4ff) : const Color(0xff7145bb),
    };
  }
}

const vitesses = [.5, .75, 1.0, 1.5, 2.0, 2.5];

enum Flash { aucun, bref, continu }

enum Cible { chiffre, jauge, ensemble }

class Seuil {
  String texte, nom;
  Encre encre;
  Flash flash;
  int cran;
  bool bip;
  Son son;
  int rappel;
  Seuil(
    this.texte,
    this.nom,
    this.encre, {
    this.flash = Flash.aucun,
    this.cran = 2,
    this.bip = false,
    this.son = Son.indicateur,
    this.rappel = 0,
  });
  double? get niveau => double.tryParse(texte.replaceAll(',', '.'));
  Seuil copie() =>
      Seuil(texte, nom, encre, flash: flash, cran: cran, bip: bip, son: son, rappel: rappel);
}

class Alertes {
  Encre base;
  List<Seuil> seuils;
  Cible cible;
  Alertes(this.base, this.seuils, {this.cible = Cible.ensemble});
  Alertes copie() => Alertes(base, [for (final s in seuils) s.copie()], cible: cible);
  static Alertes initiales(Mesure m) => switch (m) {
    Mesure.huile => Alertes(Encre.froid, [
      Seuil('85', 'Indicateur', Encre.theme, cran: 0),
      Seuil('105', 'Alerte', Encre.orange, cran: 0, son: Son.alerte),
      Seuil('115', 'Alarme', Encre.rouge, son: Son.alarme, cran: 0),
    ]),
    Mesure.regime => Alertes(Encre.theme, [
      Seuil('7000', 'Changer de rapport', Encre.rouge, son: Son.alarme, cran: 5),
    ]),
    Mesure.eau => Alertes(Encre.theme, [
      Seuil('100', 'Alarme', Encre.rouge, son: Son.alarme, cran: 0),
    ]),
    Mesure.vitesse => Alertes(Encre.theme, [Seuil('120', 'Alarme', Encre.rouge)]),
    _ => Alertes(Encre.auto, []),
  };
  bool valider() {
    if (seuils.any((s) => s.niveau?.isFinite != true) ||
        seuils.map((s) => s.niveau).toSet().length != seuils.length) {
      return false;
    }
    seuils.sort((a, b) => a.niveau!.compareTo(b.niveau!));
    return true;
  }

  Seuil? actif(double? v) {
    if (v == null || !v.isFinite) return null;
    Seuil? courant;
    for (final s in seuils) {
      final n = s.niveau;
      if (n != null && n.isFinite && v >= n && (courant == null || n > courant.niveau!)) {
        courant = s;
      }
    }
    return courant;
  }

  Color couleur(ColorScheme p, double? v, {bool chiffre = false}) {
    if (v == null || !v.isFinite) return p.onSurfaceVariant;
    if (cible == (chiffre ? Cible.jauge : Cible.chiffre)) return chiffre ? p.onSurface : p.primary;
    return (actif(v)?.encre ?? base).couleur(p);
  }
}

// Le cadre pulse, mais la mesure et les statistiques ne disparaissent jamais.
class Halo extends StatefulWidget {
  final Seuil seuil;
  final Color couleur;
  const Halo(this.seuil, this.couleur, {super.key});
  @override
  State<Halo> createState() => _HaloState();
}

class _HaloState extends State<Halo> with SingleTickerProviderStateMixin {
  late final AnimationController cycle;
  @override
  void initState() {
    super.initState();
    final bref = widget.seuil.flash == Flash.bref;
    cycle = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: bref ? 2000 : 4000),
    );
    if (bref) {
      cycle.forward();
    } else {
      cycle.repeat();
    }
  }

  @override
  void dispose() {
    cycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: cycle,
      builder: (_, _) {
        final t = cycle.value * cycle.duration!.inMilliseconds / 1000;
        final intensite = cycle.isCompleted
            ? 0.0
            : .5 - .5 * math.cos(2 * math.pi * t * vitesses[widget.seuil.cran]);
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: widget.couleur.withAlpha((intensite * 26).round()),
            border: Border.all(
              width: 3,
              color: widget.couleur.withAlpha((intensite * 230).round()),
            ),
          ),
        );
      },
    ),
  );
}

// Le franchissement se fait en montée. Une petite marge évite les bips
// en boucle lorsque la mesure oscille juste autour d'un seuil.
class SuiviSonore {
  final _armes = <Seuil, bool>{};
  final _prochain = <Seuil, Duration>{};
  void vider() {
    _armes.clear();
    _prochain.clear();
  }

  Son? suivre(Iterable<Bloc> blocs, Echantillon valeurs, Duration maintenant) {
    Son? resultat;
    final presents = <Seuil>{};
    for (final b in blocs) {
      final v = valeurs[b.mesure];
      if (v == null || !v.isFinite) continue;
      final marge = switch (b.mesure) {
        Mesure.regime => 100.0,
        Mesure.lambda || Mesure.afr => .01,
        _ => 1.0,
      };
      final seuils = b.alertes.seuils.where((s) => s.bip && s.niveau?.isFinite == true);
      final actif = seuils.where((s) => v >= s.niveau!).lastOrNull;
      for (final s in seuils) {
        presents.add(s);
        final n = s.niveau!;
        final arme = _armes[s] ?? (v < n);
        final franchi = arme && v >= n;
        _armes[s] = v < n && (arme || v <= n - marge);
        if (s != actif) {
          _prochain.remove(s);
          continue;
        }
        final delai = Duration(seconds: s.rappel);
        final rappel =
            s.rappel > 0 && maintenant >= _prochain.putIfAbsent(s, () => maintenant + delai);
        if (franchi || rappel) {
          if (resultat == null || s.son.index > resultat.index) resultat = s.son;
          if (s.rappel > 0) _prochain[s] = maintenant + delai;
        }
      }
    }
    _armes.removeWhere((s, _) => !presents.contains(s));
    _prochain.removeWhere((s, _) => !presents.contains(s));
    return resultat;
  }
}

// Une première impulsion de deux secondes ou un cycle qui se répète.
// Une atténuation partielle garde le nombre lisible.
class Pulsation extends StatefulWidget {
  final Seuil seuil;
  final Widget enfant;
  const Pulsation(this.seuil, this.enfant, {super.key});
  @override
  State<Pulsation> createState() => _PulsationState();
}

class _PulsationState extends State<Pulsation> with SingleTickerProviderStateMixin {
  late final AnimationController cycle;
  @override
  void initState() {
    super.initState();
    final bref = widget.seuil.flash == Flash.bref;
    cycle = AnimationController(
      vsync: this,
      duration: Duration(seconds: bref ? 2 : 4),
    );
    if (bref) {
      cycle.forward();
    } else {
      cycle.repeat();
    }
  }

  @override
  void dispose() {
    cycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: cycle,
    child: widget.enfant,
    builder: (_, enfant) {
      final t = cycle.value * cycle.duration!.inSeconds;
      return Opacity(
        opacity: cycle.isCompleted
            ? 1
            : .72 + .28 * math.cos(2 * math.pi * t * vitesses[widget.seuil.cran]),
        child: enfant,
      );
    },
  );
}
