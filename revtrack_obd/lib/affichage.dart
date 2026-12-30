import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'mesures.dart';
import 'theme.dart';
import 'sons.dart';
import 'catalogue.dart';

part 'editeur.dart';
part 'grille.dart';
part 'alertes.dart';

enum Vue { route, sport, perso }

enum Rendu { courbe, valeur, barre, cadran, voyant, verticale }

IconData iconeMesure(Mesure m) => switch (m) {
  Mesure.huile => Icons.water_drop_outlined,
  Mesure.eau => Icons.thermostat_outlined,
  Mesure.admission => Icons.air,
  Mesure.regime => Icons.speed,
  Mesure.vitesse => Icons.navigation_outlined,
  _ => Icons.show_chart,
};

class Bloc {
  Mesure mesure;
  Rendu rendu;
  bool min, moy, max;
  Alertes alertes;
  double bas, haut;
  Bloc(
    this.mesure, {
    this.rendu = Rendu.courbe,
    this.min = false,
    this.moy = false,
    this.max = false,
  }) : bas = mesure.min,
       haut = mesure.max,
       alertes = Alertes.initiales(mesure);

  bool get stats => min || moy || max;
  double fraction(double valeur) => ((valeur - bas) / (haut - bas)).clamp(0, 1).toDouble();
  bool alerte(double? v) => alertes.actif(v)?.encre == Encre.rouge;
  Color couleur(ColorScheme p, double? v) => alertes.couleur(p, v);
  String indication(double? v) => v == null ? 'Hors ligne' : alertes.actif(v)?.nom ?? '';
}

class Disposition {
  final Grille grille;
  Bloc? get principal => grille.lignes == 4 ? grille.grand : null;
  List<Bloc> get auxiliaires => grille.auxiliaires;
  Disposition(Bloc bloc, List<Mesure> mesures, {Mesure? second})
    : grille = Grille.secondaires(mesures) {
    grille.grand = bloc;
    if (second != null) {
      grille.auxiliaires.addAll([
        Bloc(Mesure.vitesse, rendu: Rendu.valeur),
        Bloc(second, rendu: Rendu.valeur),
      ]);
    }
  }

  static List<Disposition> initiales(Profil profil) => profil.generique
      ? [
          Disposition(Bloc(Mesure.eau, rendu: Rendu.cadran, min: true, moy: true, max: true), [
            Mesure.admission,
            Mesure.regime,
            Mesure.vitesse,
            Mesure.charge,
          ]),
          Disposition(Bloc(Mesure.regime, rendu: Rendu.barre, max: true), [
            Mesure.eau,
            Mesure.admission,
            Mesure.regime,
            Mesure.vitesse,
          ], second: Mesure.charge),
        ]
      : [
          Disposition(Bloc(Mesure.huile, rendu: Rendu.cadran, min: true, moy: true, max: true), [
            Mesure.eau,
            Mesure.admission,
            Mesure.regime,
            Mesure.vitesse,
          ]),
          Disposition(Bloc(Mesure.regime, rendu: Rendu.barre, max: true), [
            Mesure.huile,
            Mesure.eau,
            Mesure.admission,
            Mesure.lambda,
          ], second: Mesure.charge),
        ];
}

class Affichage extends StatefulWidget {
  final Telemetrie donnees;
  final List<Disposition> pages;
  final Vue vue;
  final PagesPerso perso;
  final Profil profil;
  final ValueChanged<Vue> choisir;
  final VoidCallback? sauvegarder;
  const Affichage({
    super.key,
    required this.donnees,
    required this.pages,
    required this.profil,
    required this.vue,
    required this.perso,
    required this.choisir,
    this.sauvegarder,
  });

  @override
  State<Affichage> createState() => _AffichageState();
}

class _AffichageState extends State<Affichage> {
  bool edition = false;
  Bloc? cible;
  Grille? zone;
  int? col, ligne;
  bool rampe = false;
  Grille get active => widget.vue == Vue.perso ? widget.perso.grille : page.grille;
  void ouvrir(Bloc b, {Grille? g, int? x, int? y, bool sport = false}) {
    setState(() {
      cible = b;
      zone = g;
      col = x;
      ligne = y;
      rampe = sport;
    });
  }

  void fermer() {
    setState(() => cible = null);
    widget.sauvegarder?.call();
  }

  List<Bloc> get visibles => [
    if (active.lignes == 4) ...[active.grand, ...active.auxiliaires],
    for (final c in active.cases) c.bloc,
  ];
  void ajout([int? x, int? y]) {
    final libres = widget.profil.mesures.where((m) => !visibles.any((b) => b.mesure == m));
    final b = Bloc(libres.firstOrNull ?? Mesure.regime, rendu: Rendu.valeur);
    for (final r in [Rendu.valeur, Rendu.verticale, Rendu.cadran]) {
      final taille = r == Rendu.valeur ? (1, 2) : formats(r).first;
      if (active.organiser(active.lignes, essaiSeul: true, cible: b, taille: taille, x: x, y: y)) {
        ouvrir(b..rendu = r, g: active, x: x, y: y);
        return;
      }
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Grille pleine. Ouvre Page pour l’agrandir ou réduis un indicateur.'),
        ),
      );
  }

  final suivi = SuiviSonore();
  final lecteur = LecteurBip();
  bool erreurAudio = false;

  Future<void> jouer(Son son) async {
    final ok = await lecteur.jouer(son);
    if (!mounted) return;
    if (!ok && !erreurAudio) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Son indisponible sur cet appareil.')));
    }
    erreurAudio = !ok;
  }

  @override
  void didUpdateWidget(Affichage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (edition ||
        !tele.simulation ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
        ModalRoute.of(context)?.isCurrent != true) {
      suivi.vider();
      return;
    }
    final son = suivi.suivre(visibles, tele.valeurs, tele.horloge.elapsed);
    if (son != null) unawaited(jouer(son));
  }

  @override
  void dispose() {
    unawaited(lecteur.fermer());
    super.dispose();
  }

  Disposition get page => widget.pages[widget.vue.index];
  Telemetrie get tele => widget.donnees;
  ColorScheme get p => Theme.of(context).colorScheme;

  Widget commandes() => edition
      ? commandesEdition()
      : Row(
          children: [
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.outlineVariant,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Row(
                    children: [
                      for (final vue in Vue.values)
                        Expanded(
                          child: TextButton(
                            style: TextButton.styleFrom(
                              backgroundColor: vue == widget.vue ? p.surface : null,
                              foregroundColor: vue == widget.vue ? p.primary : p.onSurfaceVariant,
                              minimumSize: const Size(40, 37),
                              padding: EdgeInsets.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                            onPressed: () {
                              setState(() => edition = false);
                              widget.choisir(vue);
                            },
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                const ['Route', 'Sport', 'Perso'][vue.index],
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            if (MediaQuery.sizeOf(context).width < 310)
              IconButton(
                tooltip: 'Modifier',
                onPressed: tele.simulation ? () => setState(() => edition = true) : null,
                icon: const Icon(Icons.edit_outlined, size: 16),
              )
            else
              TextButton.icon(
                style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
                onPressed: tele.simulation ? () => setState(() => edition = !edition) : null,
                icon: Icon(edition ? Icons.check : Icons.edit_outlined, size: 16),
                label: Text(
                  edition ? 'Terminer' : 'Modifier',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
          ],
        );

  // L'animation cible la valeur, la jauge ou les deux. Les stats restent fixes.
  Widget animer(Bloc b, Widget contenu, {bool chiffre = false}) {
    if (edition ||
        MediaQuery.disableAnimationsOf(context) ||
        b.alertes.cible == (chiffre ? Cible.jauge : Cible.chiffre)) {
      return contenu;
    }
    final seuil = b.alertes.actif(tele.valeurs[b.mesure]);
    if (seuil == null || seuil.flash == Flash.aucun) return contenu;
    return Pulsation(seuil, contenu, key: ObjectKey(seuil));
  }

  Widget avecReglage(Bloc b, Widget contenu, {bool principal = false}) {
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(16)),
          child: contenu,
        ),
        if (edition && cible == null)
          Positioned(
            top: 0,
            right: 0,
            child: IconButton(
              tooltip: 'Régler ${b.mesure.nom}',
              style: IconButton.styleFrom(
                backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              ),
              icon: Icon(Icons.settings_outlined, size: 19, color: p.primary),
              onPressed: () => ouvrir(
                b,
                g: active.cases.any((c) => c.bloc == b) ? active : null,
                sport: principal,
              ),
            ),
          ),
      ],
    );
  }

  // La taille est calculée par le widget qui dispose de la place.
  // FittedBox reste un filet de sécurité pour les libellés les plus longs.
  Widget libelle(Mesure m, double taille) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (cible == null) ...[
          Icon(iconeMesure(m), size: taille * 1.24, color: p.primary),
          SizedBox(width: taille * .36),
        ],
        Text(
          cible == null
              ? m.nom
              : switch (m) {
                  Mesure.eau => 'Eau',
                  Mesure.huile => 'Huile',
                  Mesure.admission => 'Air',
                  _ => m.nom,
                },
          style: TextStyle(
            color: p.onSurfaceVariant,
            fontSize: taille,
            height: 1.14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );

  // Proportions du tableau de bord. La place disponible reste calculée
  // pour chaque instrument, y compris après une rotation ou un redimensionnement.
  static const double echelleCadran = .86;
  static const double echelleTuile = .79;
  static const double echelleStats = .87;

  // Préserver les petits chiffres déjà contraints par la taille du widget.
  double ajuster(double disponible, double echelle, double plancher) =>
      math.min(disponible, math.max(plancher, disponible * echelle));

  Widget valeur(Bloc b, double disponible, {bool grand = false}) {
    final taille = cible != null
        ? math.min(disponible, 28.0)
        : ajuster(disponible, grand ? echelleCadran : echelleTuile, 32.0);
    final m = b.mesure, v = tele.valeurs[m];
    final teinte = b.alertes.couleur(p, v, chiffre: true);
    return animer(
      b,
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: grand ? CrossAxisAlignment.start : CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              m.format(v),
              style: TextStyle(
                color: teinte,
                fontSize: taille,
                height: 1.04,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
                letterSpacing: -taille * .034,
              ),
            ),
            if (m.unite.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(left: taille * .09, top: grand ? taille * .115 : 0),
                child: Text(
                  m.unite,
                  style: TextStyle(
                    fontSize: taille * (grand ? .36 : .355),
                    fontWeight: FontWeight.w500,
                    height: 1.1,
                    color: p.onSurfaceVariant,
                  ),
                ),
              ),
            if (!grand && b.alerte(v))
              Text(
                ' !',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: taille * .44,
                  height: 1,
                  color: teinte,
                ),
              ),
          ],
        ),
      ),
      chiffre: true,
    );
  }

  // Tous les chiffres gardent la même taille pendant la simulation.
  // On réserve aussi la place de l'unité et du point d'alerte.
  double tailleValeur(Mesure m, double largeur, double hauteur) {
    final place = switch (m) {
      Mesure.regime => 3.65,
      Mesure.lambda || Mesure.afr || Mesure.turbo => 2.90,
      Mesure.vitesse => 2.90,
      _ => 2.50,
    };
    return math.min(largeur / place, hauteur * .91);
  }

  Widget stats(Bloc b) => LayoutBuilder(
    builder: (context, c) {
      final m = b.mesure, s = tele.series[m]?.bilan;
      final liste = [
        if (b.min) ('Min.', s?.min),
        if (b.moy) ('Moy.', s?.moyenne),
        if (b.max) ('Max.', s?.max),
      ];
      final colonne = c.maxWidth / liste.length;
      final taille = ajuster(math.min(c.maxHeight * .48, colonne * .30), echelleStats, 17.0);
      return Row(
        children: [
          for (final (i, element) in liste.indexed) ...[
            if (i > 0)
              SizedBox(
                height: c.maxHeight * .72,
                child: VerticalDivider(width: 1, thickness: 1, color: p.outlineVariant),
              ),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      element.$1,
                      style: TextStyle(
                        color: p.onSurfaceVariant,
                        height: 1.1,
                        fontSize: taille * .62,
                      ),
                    ),
                    SizedBox(height: taille * .12),
                    Text(
                      m.format(element.$2),
                      style: TextStyle(
                        color: p.onSurface,
                        height: 1.05,
                        fontSize: taille,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      );
    },
  );

  // L'arc de 240° occupe deux rayons en largeur et un rayon et demi
  // en hauteur. Les marges protègent le point et les extrémités de l'arc.
  Widget cadran(Bloc b, {bool principal = true}) {
    final m = b.mesure, v = tele.valeurs[m];
    final teinte = b.couleur(p, v);
    final indication = b.indication(v);
    return avecReglage(
      b,
      LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth, h = c.maxHeight;
          final marge = math.min(w, h) * .034;
          final bilan = b.stats ? math.min(h * (principal ? .156 : .21), w * .17) : 0.0;
          final disponible = h - bilan - 2 * marge;
          final r = math.min((w - 2 * marge) / 2.16, disponible / 1.66);
          final compact = r < 100;
          final centre = Offset(w / 2, marge + disponible / 2 + r * .25);
          final taille = compact ? .54 : .45;
          Widget zone(double y, double largeur, double hauteur, Widget enfant) =>
              Positioned.fromRect(
                rect: Rect.fromCenter(
                  center: centre + Offset(0, y * r),
                  width: largeur * r,
                  height: hauteur * r,
                ),
                child: Center(child: enfant),
              );
          return Stack(
            children: [
              Positioned.fromRect(
                rect: Rect.fromCenter(
                  center: centre - Offset(0, r * .25),
                  width: r * 2.16,
                  height: r * 1.66,
                ),
                child: animer(
                  b,
                  CustomPaint(painter: Cadran(b.bas, b.haut, v, p, teinte, miniature: compact)),
                ),
              ),
              zone(
                compact ? -.43 : -.315,
                compact ? 1.32 : .96,
                compact ? .24 : .17,
                libelle(m, r * (compact ? .17 : .102)),
              ),
              zone(
                .045,
                compact ? 1.53 : 1.32,
                compact ? .59 : .49,
                valeur(
                  b,
                  math.min(r * taille, tailleValeur(m, r * (compact ? 1.53 : 1.32), r * .62)),
                  grand: true,
                ),
              ),
              if (indication.isNotEmpty)
                zone(
                  compact ? .45 : .407,
                  compact ? 1.24 : 1.01,
                  compact ? .185 : .14,
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      indication,
                      style: TextStyle(
                        color: teinte,
                        height: 1.12,
                        fontWeight: FontWeight.w600,
                        fontSize: r * (compact ? .15 : .103),
                      ),
                    ),
                  ),
                ),
              if (b.stats)
                Positioned(
                  bottom: marge,
                  height: bilan,
                  left: marge,
                  right: marge,
                  child: stats(b),
                ),
            ],
          );
        },
      ),
      principal: principal,
    );
  }

  Widget tuile(Bloc b, [bool pivoter = false, bool principal = false]) {
    if (b.rendu == Rendu.cadran) return cadran(b, principal: principal);
    final m = b.mesure, v = tele.valeurs[m];
    final couleur = b.couleur(p, v);
    final part = v == null ? 0.0 : b.fraction(v);
    return avecReglage(
      b,
      LayoutBuilder(
        builder: (context, c) {
          final court = math.min(c.maxWidth, c.maxHeight);
          final marge = court * .066;
          final w = c.maxWidth - 2 * marge, h = c.maxHeight - 2 * marge;
          final bilan = b.stats ? math.min(h * .245, w * .22) : 0.0;
          final titre = math.min(w * .165, h * (b.stats ? .18 : .205));
          final corps = h - titre - bilan;
          final vertical = b.rendu == (pivoter ? Rendu.barre : Rendu.verticale);
          if (vertical && h > w * 1.35) {
            final serie = tele.series[m]?.bilan;
            final nom = m == Mesure.eau
                ? 'Eau'
                : m == Mesure.huile
                ? 'Huile'
                : m.nom;
            Widget stat(String nom, double? v) => Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        nom,
                        style: TextStyle(color: p.onSurfaceVariant, fontSize: w * .15),
                      ),
                      Text(
                        m.format(v),
                        style: TextStyle(fontSize: w * .22, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            );
            return Padding(
              padding: EdgeInsets.all(marge),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        if (edition && cible == null) SizedBox(height: math.min(h * .2, 42.0)),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              children: [
                                Icon(iconeMesure(m), size: w * .2, color: p.primary),
                                Text(
                                  nom,
                                  style: TextStyle(fontSize: w * .175, color: p.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(flex: 2, child: Center(child: valeur(b, w * .36))),
                        if (b.min) stat('Min.', serie?.min),
                        if (b.moy) stat('Moy.', serie?.moyenne),
                        if (b.max) stat('Max.', serie?.max),
                      ],
                    ),
                  ),
                  SizedBox(width: marge),
                  SizedBox(
                    width: w * .088,
                    height: h * .92,
                    child: RotatedBox(
                      quarterTurns: -1,
                      child: animer(
                        b,
                        LinearProgressIndicator(
                          value: part,
                          color: couleur,
                          backgroundColor: p.outlineVariant,
                          borderRadius: BorderRadius.circular(w * .04),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }
          final voyant = b.rendu == Rendu.voyant;
          final trace = b.rendu == Rendu.courbe;
          if (trace && w > h * 2.7) {
            return Padding(
              padding: EdgeInsets.all(marge),
              child: Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          flex: 3,
                          child: Align(alignment: Alignment.centerLeft, child: libelle(m, h * .21)),
                        ),
                        Expanded(
                          flex: 6,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: valeur(b, tailleValeur(m, w * .45, h * .68)),
                          ),
                        ),
                        if (b.stats) Expanded(flex: 4, child: stats(b)),
                      ],
                    ),
                  ),
                  SizedBox(width: marge),
                  Expanded(
                    flex: 6,
                    child: Padding(
                      padding: EdgeInsets.only(right: edition && cible == null ? 44 : 0),
                      child: SizedBox.expand(
                        child: animer(
                          b,
                          CustomPaint(
                            painter: Trace(tele.series[m]?.points ?? [], b.bas, b.haut, couleur),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }
          final barre = b.rendu == (pivoter ? Rendu.verticale : Rendu.barre);
          final epaisseur = math.min(w, h) * .075;
          final graphe = trace
              ? corps * .38
              : barre
              ? corps * .24
              : 0.0;
          final hauteur = corps - graphe;
          final largeur =
              w -
              (vertical
                  ? epaisseur + marge
                  : voyant
                  ? court * .20
                  : 0.0);
          final taille = math.min(tailleValeur(m, largeur, hauteur), trace ? w * .31 : w * .42);
          final trait = animer(
            b,
            LinearProgressIndicator(
              value: part,
              minHeight: epaisseur,
              color: couleur,
              backgroundColor: p.outlineVariant,
              borderRadius: BorderRadius.circular(epaisseur / 2),
            ),
          );
          return Padding(
            padding: EdgeInsets.all(marge),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: titre,
                  child: Padding(
                    padding: EdgeInsets.only(right: edition && cible == null ? 38 : 0),
                    child: Align(
                      alignment: cible != null ? Alignment.center : Alignment.centerLeft,
                      child: libelle(m, math.min(w * .095, titre * .79)),
                    ),
                  ),
                ),
                SizedBox(
                  height: hauteur,
                  child: Row(
                    children: [
                      if (voyant)
                        SizedBox(
                          width: court * .20,
                          child: Align(
                            alignment: cible != null ? Alignment.center : Alignment.centerLeft,
                            child: animer(
                              b,
                              Icon(Icons.circle, color: couleur, size: court * .145),
                            ),
                          ),
                        ),
                      Expanded(
                        child: Align(
                          alignment: cible != null ? Alignment.center : Alignment.centerLeft,
                          child: valeur(b, taille),
                        ),
                      ),
                      if (vertical) ...[
                        SizedBox(width: marge),
                        SizedBox(
                          width: epaisseur,
                          height: hauteur * .91,
                          child: RotatedBox(quarterTurns: -1, child: trait),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trace)
                  SizedBox(
                    height: graphe,
                    child: animer(
                      b,
                      CustomPaint(
                        painter: Trace(tele.series[m]?.points ?? [], b.bas, b.haut, couleur),
                      ),
                    ),
                  ),
                if (barre)
                  SizedBox(
                    height: graphe,
                    child: Center(child: trait),
                  ),
                if (b.stats) SizedBox(height: bilan, child: stats(b)),
              ],
            ),
          );
        },
      ),
      principal: principal,
    );
  }

  Widget sport(Bloc b, {bool seul = false}) {
    final v = tele.valeurs[b.mesure];
    final part = v == null ? 0.0 : b.fraction(v);
    Widget nombre(Bloc bloc, {bool grand = false}) => LayoutBuilder(
      builder: (context, c) => Center(
        child: valeur(bloc, tailleValeur(bloc.mesure, c.maxWidth, c.maxHeight), grand: grand),
      ),
    );
    final principal = b.rendu == Rendu.barre && b.mesure == Mesure.regime
        ? avecReglage(
            b,
            LayoutBuilder(
              builder: (context, c) {
                final marge = math.min(c.maxHeight, c.maxWidth) * .062;
                final legende = b.indication(v);
                return Padding(
                  padding: EdgeInsets.all(marge),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 18,
                        child: Padding(
                          padding: EdgeInsets.only(right: edition && cible == null ? 42 : 0),
                          child: animer(
                            b,
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (int i = 0; i < 32; i++)
                                  Expanded(
                                    child: Container(
                                      margin: const EdgeInsets.symmetric(horizontal: 1),
                                      color: i / 32 >= part
                                          ? p.outlineVariant
                                          : b.couleur(p, b.bas + (i + 1) * (b.haut - b.bas) / 32),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Expanded(flex: 49, child: nombre(b, grand: true)),
                      Expanded(
                        flex: 12,
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              legende,
                              style: TextStyle(
                                color: b.couleur(p, v),
                                height: 1.08,
                                fontWeight: FontWeight.w600,
                                fontSize: c.maxHeight * .079,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (b.stats) Expanded(flex: 21, child: stats(b)),
                    ],
                  ),
                );
              },
            ),
            principal: true,
          )
        : tuile(b, false, true);
    if (seul || active.auxiliaires.isEmpty) return principal;
    return Column(
      children: [
        Expanded(flex: 3, child: principal),
        const SizedBox(height: 7),
        Expanded(
          flex: 2,
          child: Row(
            children: [
              for (final b in active.auxiliaires)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: b.rendu != Rendu.valeur || b.stats
                        ? tuile(b)
                        : avecReglage(
                            b,
                            LayoutBuilder(
                              builder: (context, c) => Column(
                                children: [
                                  Expanded(
                                    child: Center(
                                      child: libelle(
                                        b.mesure,
                                        math.min(c.maxWidth * .085, c.maxHeight * .18),
                                      ),
                                    ),
                                  ),
                                  Expanded(flex: 2, child: nombre(b)),
                                ],
                              ),
                            ),
                          ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget commandesEdition() {
    final perso = widget.perso;
    final g = active;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Material(
                color: p.surface,
                borderRadius: BorderRadius.circular(13),
                child: PopupMenuButton<int>(
                  tooltip: 'Réglages de la page',
                  child: SizedBox(
                    height: 46,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.dashboard_customize_outlined, size: 17, color: p.primary),
                        const SizedBox(width: 5),
                        const Text('Page'),
                      ],
                    ),
                  ),
                  itemBuilder: (_) => [
                    for (final r in [4, 6, 8])
                      CheckedPopupMenuItem(
                        value: r,
                        checked: r == g.lignes,
                        child: Text(r == 4 ? 'Cadran + 4 × 4' : 'Grille $r × 4'),
                      ),
                    if (widget.vue == Vue.perso) const PopupMenuDivider(),
                    if (widget.vue == Vue.perso)
                      const PopupMenuItem(value: 0, child: Text('Nouvelle page')),
                    if (widget.vue == Vue.perso && perso.grilles.length > 1)
                      const PopupMenuItem(value: -1, child: Text('Supprimer la page')),
                  ],
                  onSelected: (r) async {
                    if (r == -1) {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text('Supprimer la page ${perso.active + 1} ?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Annuler'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Supprimer'),
                            ),
                          ],
                        ),
                      );
                      if (!mounted || ok != true) return;
                      setState(() {
                        perso.grilles.removeAt(perso.active);
                        perso.active = math.min(perso.active, perso.grilles.length - 1);
                      });
                    } else if (r == 0) {
                      setState(() {
                        perso.grilles.add(Grille(widget.profil));
                        perso.active = perso.grilles.length - 1;
                      });
                    } else if (!g.changerFormat(r, widget.profil)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Place insuffisante. Réduis une tuile ou choisis une grille plus grande.',
                          ),
                        ),
                      );
                    } else {
                      setState(() {});
                    }
                    widget.sauvegarder?.call();
                  },
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: TextButton(
                onPressed: ajout,
                style: TextButton.styleFrom(
                  backgroundColor: p.surface,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 46),
                ),
                child: const FittedBox(
                  child: Row(
                    children: [Icon(Icons.add, size: 17), SizedBox(width: 4), Text('Ajouter')],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: FilledButton(
                onPressed: () => setState(() {
                  edition = false;
                  suivi.vider();
                }),
                style: FilledButton.styleFrom(
                  backgroundColor: p.primary,
                  foregroundColor: p.onPrimary,
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
                child: const FittedBox(child: Text('Terminer')),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Appui long pour déplacer · Engrenage pour régler',
          style: TextStyle(color: p.onSurfaceVariant, fontSize: 12),
        ),
      ],
    );
  }

  Widget barrePages() => DropdownButton<int>(
    isExpanded: true,
    underline: const SizedBox(),
    value: widget.perso.active,
    items: [
      for (int i = 0; i < widget.perso.grilles.length; i++)
        DropdownMenuItem(value: i, child: Text('Page ${i + 1}')),
    ],
    onChanged: (i) {
      if (i != null) {
        setState(() => widget.perso.active = i);
        widget.sauvegarder?.call();
      }
    },
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, taille) {
      if (cible != null) {
        return Editeur(
          key: ObjectKey(cible),
          bloc: cible!,
          profil: widget.profil,
          grille: zone,
          x: col,
          y: ligne,

          fermer: fermer,
          jouer: jouer,
          apercu: (b) => rampe ? sport(b, seul: true) : tuile(b),
        );
      }
      final large =
          taille.maxWidth > 545 && MediaQuery.orientationOf(context) == Orientation.landscape;
      final perso = widget.vue == Vue.perso;
      final menu = perso && widget.perso.grilles.length > 1;
      final libre = taille.maxHeight - (edition ? 82 : 60) - (menu ? 48 : 0);
      final nomActif =
          !edition &&
          tele.simulation &&
          visibles.any(
            (b) =>
                b != active.grand &&
                b.alertes.actif(tele.valeurs[b.mesure])?.nom.isNotEmpty == true,
          );
      final hauteur = math.max(large ? 196.0 : 470.0, libre - (nomActif ? 26 : 0));
      final face = active.lignes == 4 ? active.grand : null;
      final haut = widget.vue == Vue.sport ? 0.46 : 0.49;
      final principal = face == null ? null : sport(face);
      final alertesActives = [
        if (!edition && tele.simulation)
          for (final b in visibles)
            if (b != face ||
                b.rendu != Rendu.cadran && !(b.mesure == Mesure.regime && b.rendu == Rendu.barre))
              if (b.indication(tele.valeurs[b.mesure]).trim().isNotEmpty &&
                  tele.valeurs[b.mesure] != null)
                b,
      ];
      final secondaires = Plan(
        grille: active,
        edition: edition,
        paysage: large && face == null,
        dessiner: tuile,
        ajouter: ajout,
        actualiser: () {
          setState(() {});
          widget.sauvegarder?.call();
        },
      );
      return SingleChildScrollView(
        child: Column(
          children: [
            commandes(),
            if (menu) barrePages(),
            if (alertesActives.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    for (final b in alertesActives)
                      Text.rich(
                        TextSpan(
                          text: '${b.mesure.nom}  ',
                          children: [
                            TextSpan(
                              text: b.indication(tele.valeurs[b.mesure]),
                              style: TextStyle(
                                color: b.alertes.actif(tele.valeurs[b.mesure])!.encre.couleur(p),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        style: TextStyle(fontSize: 13, color: p.onSurfaceVariant),
                      ),
                  ],
                ),
              ),

            const SizedBox(height: 9),
            SizedBox(
              height: hauteur,
              child: principal == null
                  ? secondaires
                  : large
                  ? Row(
                      children: [
                        Expanded(child: principal),
                        const SizedBox(width: 14),
                        Expanded(child: secondaires),
                      ],
                    )
                  : Column(
                      children: [
                        SizedBox(height: (hauteur - 10) * haut, child: principal),
                        const SizedBox(height: 10),
                        SizedBox(height: (hauteur - 10) * (1 - haut), child: secondaires),
                      ],
                    ),
            ),
          ],
        ),
      );
    },
  );
}

class Trace extends CustomPainter {
  final List<double> valeurs;
  final double min, max;
  final Color couleur;
  final int? indice;
  Trace(this.valeurs, this.min, this.max, this.couleur, {this.indice});
  @override
  void paint(Canvas canvas, Size size) {
    if (valeurs.isEmpty) return;
    double x(int i) => size.width * i / math.max(1, valeurs.length - 1);
    // Chaque coupure interrompt le trait, sans décaler le curseur temporel.
    int i = 0;
    while (i < valeurs.length) {
      if (!valeurs[i].isFinite) {
        i++;
        continue;
      }
      final debut = i;
      final chemin = Path();
      while (i < valeurs.length && valeurs[i].isFinite) {
        final fraction = max == min ? .5 : ((valeurs[i] - min) / (max - min)).clamp(0, 1);
        final y = (size.height - 4) * (1 - fraction) + 2;
        if (i == debut) {
          chemin.moveTo(x(i), y);
          if (i + 1 == valeurs.length || !valeurs[i + 1].isFinite) {
            canvas.drawCircle(Offset(x(i), y), 1.6, Paint()..color = couleur);
          }
        } else {
          chemin.lineTo(x(i), y);
        }
        i++;
      }
      canvas.drawPath(
        chemin,
        Paint()
          ..color = couleur
          ..strokeWidth = 1.8
          ..style = PaintingStyle.stroke,
      );
      chemin
        ..lineTo(x(i - 1), size.height)
        ..lineTo(x(debut), size.height)
        ..close();
      canvas.drawPath(chemin, Paint()..color = couleur.withAlpha(23));
    }
    if (indice != null) {
      canvas.drawLine(
        Offset(x(indice!), 0),
        Offset(x(indice!), size.height),
        Paint()..color = couleur,
      );
    }
  }

  @override
  bool shouldRepaint(Trace oldDelegate) => true;
}

class Cadran extends CustomPainter {
  final double min, max;
  final double? valeur;
  final ColorScheme p;
  final Color couleur;
  final bool miniature;
  Cadran(this.min, this.max, this.valeur, this.p, this.couleur, {this.miniature = false});

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.min(size.width / 2.16, size.height / 1.66);
    if (r <= 0) return;
    final milieu = Offset(size.width / 2, size.height / 2 + r * .25);
    const debut = -7 * math.pi / 6;
    const angle = 4 * math.pi / 3;
    final cadre = Rect.fromCircle(center: milieu, radius: r);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r * (miniature ? .078 : .060)
      ..color = p.outlineVariant;
    final part = valeur == null ? 0.0 : ((valeur! - min) / (max - min)).clamp(0.0, 1.0).toDouble();
    canvas.drawArc(cadre, debut, angle, false, paint);
    if (part > 0) canvas.drawArc(cadre, debut, angle * part, false, paint..color = couleur);

    final divisions = miniature ? 8 : 40;
    final trait = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i <= divisions; i++) {
      final direction = Offset.fromDirection(debut + angle * i / divisions);
      final grand = i % (divisions ~/ 4) == 0;
      trait
        ..color = grand ? p.onSurfaceVariant : p.outlineVariant
        ..strokeWidth = math.max(1.0, r * (grand ? .014 : .009));
      canvas.drawLine(
        milieu + direction * (r * .91),
        milieu + direction * (r * (grand ? .82 : .875)),
        trait,
      );
      if (grand && !miniature) {
        final nombre = min + (max - min) * i / divisions;
        final texte = TextPainter(
          text: TextSpan(
            text: nombre.toStringAsFixed(max - min < 5 ? 2 : 0).replaceAll('.', ','),
            style: TextStyle(
              fontFamily: 'Roboto',
              fontSize: r * .091,
              height: 1,
              fontWeight: FontWeight.w500,
              color: p.onSurfaceVariant,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final facteur = math.min(1.0, r * .24 / texte.width);
        final pos = milieu + direction * (r * .715);
        canvas.save();
        canvas.translate(pos.dx, pos.dy);
        canvas.scale(facteur);
        texte.paint(canvas, Offset(-texte.width / 2, -texte.height / 2));
        canvas.restore();
        texte.dispose();
      }
    }
    if (valeur != null) {
      final pos = milieu + Offset.fromDirection(debut + angle * part, r);
      canvas.drawCircle(pos, r * .061, Paint()..color = p.surface);
      canvas.drawCircle(pos, r * .046, Paint()..color = couleur);
    }
  }

  @override
  bool shouldRepaint(Cadran old) =>
      valeur != old.valeur ||
      min != old.min ||
      max != old.max ||
      couleur != old.couleur ||
      p != old.p ||
      miniature != old.miniature;
}
