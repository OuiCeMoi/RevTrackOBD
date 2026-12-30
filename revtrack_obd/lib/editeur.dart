part of 'affichage.dart';

// Le brouillon ne partage aucun objet mutable avec la tuile affichée.
class Editeur extends StatefulWidget {
  final Bloc bloc;
  final Profil profil;
  final Grille? grille;
  final int? x, y;

  final VoidCallback fermer;
  final Widget Function(Bloc) apercu;
  final Future<void> Function(Son) jouer;
  const Editeur({
    super.key,
    required this.bloc,
    required this.profil,
    required this.grille,
    this.x,
    this.y,

    required this.fermer,
    required this.apercu,
    required this.jouer,
  });
  @override
  State<Editeur> createState() => _EditeurState();
}

class _EditeurState extends State<Editeur> {
  late final Bloc b;
  late final Placement? origine;
  late Format taille;
  late List<Format> tailles;
  late String bas, haut;
  final scroll = ScrollController();
  int volet = 0, revision = 0, zone = 0, exemple = 0;
  bool libre = false;
  String erreur = '';
  bool get ajouter => widget.grille != null && origine == null;
  Mesure get m => b.mesure;
  Alertes get a => b.alertes;
  List<Seuil> get seuils => a.seuils;
  Seuil get s => seuils[zone];
  ColorScheme get p => Theme.of(context).colorScheme;
  static const noms = ['', 'Indicateur', 'Alerte', 'Alarme'];
  static const styles = {
    Rendu.valeur: 'Valeur',
    Rendu.barre: 'Barre horizontale',
    Rendu.cadran: 'Manomètre',
    Rendu.courbe: 'Courbe',
    Rendu.verticale: 'Barre verticale',
    Rendu.voyant: 'Voyant',
  };
  @override
  void initState() {
    super.initState();
    final src = widget.bloc;
    b = Bloc(src.mesure, rendu: src.rendu, min: src.min, moy: src.moy, max: src.max)
      ..bas = src.bas
      ..haut = src.haut
      ..alertes = src.alertes.copie();
    origine = widget.grille?.cases.where((c) => c.bloc == src).firstOrNull;
    taille = origine?.taille ?? (b.rendu == Rendu.valeur ? (1, 2) : formats(b.rendu).first);
    actualiserTailles();
    echelle();
    selection(math.max(0, seuils.length - 1));
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  String nombre(double n) => n.toString().replaceFirst(RegExp(r'\.0$'), '').replaceAll('.', ',');
  double? lire(String v) => double.tryParse(v.trim().replaceAll(',', '.'));
  void echelle() {
    revision++;
    bas = nombre(b.bas);
    haut = nombre(b.haut);
  }

  void actualiserTailles() {
    final g = widget.grille;
    tailles = formats(b.rendu)
        .where(
          (f) =>
              g == null ||
              g.organiser(
                g.lignes,
                essaiSeul: true,
                cible: widget.bloc,
                taille: f,
                x: widget.x,
                y: widget.y,
              ),
        )
        .toList();
    if (tailles.isNotEmpty && !tailles.contains(taille)) taille = tailles.first;
  }

  void selection(int i) {
    zone = i;
    libre = seuils.isNotEmpty && !noms.contains(s.nom);
    exemple = 0;
  }

  void modifier(VoidCallback action) {
    setState(() {
      erreur = '';
      action();
    });
  }

  void basculer(int i) {
    FocusScope.of(context).unfocus();
    modifier(() {
      volet = i;
      exemple = 0;
    });
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void erreurDans(int i, String texte) {
    basculer(i);
    setState(() => erreur = texte);
  }

  bool verifierSeuils() {
    final vus = <double>{};
    for (final (i, seuil) in seuils.indexed) {
      final v = seuil.niveau;
      if (v == null || !v.isFinite || !vus.add(v)) {
        selection(i);
        erreurDans(
          1,
          v == null || !v.isFinite
              ? 'Saisis une valeur pour ce seuil.'
              : 'Ce seuil existe déjà. Choisis une autre valeur.',
        );
        return false;
      }
    }
    return true;
  }

  void enregistrer() {
    final lo = lire(bas), hi = lire(haut);
    if (lo == null ||
        hi == null ||
        !lo.isFinite ||
        !hi.isFinite ||
        lo >= hi ||
        !(hi - lo).isFinite) {
      erreurDans(0, 'La borne haute doit dépasser la borne basse.');
      return;
    }
    if (!verifierSeuils()) return;
    final g = widget.grille;
    if (g != null &&
        (tailles.isEmpty ||
            !g.organiser(g.lignes, cible: widget.bloc, taille: taille, x: widget.x, y: widget.y))) {
      erreurDans(0, 'Place insuffisante. Réduis une tuile ou agrandis la grille.');
      return;
    }
    for (final seuil in seuils) {
      seuil.nom = seuil.nom.trim();
    }
    a.valider();
    if (b.rendu == Rendu.valeur && a.cible == Cible.jauge) a.cible = Cible.ensemble;
    widget.bloc
      ..mesure = m
      ..rendu = b.rendu
      ..min = b.min
      ..moy = b.moy
      ..max = b.max
      ..bas = lo
      ..haut = hi
      ..alertes = a;
    widget.fermer();
  }

  void ajouterSeuil() {
    if (!verifierSeuils()) return;
    final pas = switch (m) {
      Mesure.regime => 500.0,
      Mesure.lambda => .05,
      Mesure.afr => .5,
      Mesure.huile || Mesure.vitesse => 10.0,
      _ => 5.0,
    };
    final utilises = seuils.map((v) => v.niveau!).toSet();
    double n = utilises.isEmpty
        ? switch (m) {
            Mesure.huile => 115.0,
            Mesure.regime => 7000.0,
            Mesure.eau => 100.0,
            Mesure.vitesse => 120.0,
            Mesure.admission => 45.0,
            Mesure.lambda => 1.1,
            Mesure.afr => 17.0,
            Mesure.charge => 80.0,
            _ => 10.0,
          }
        : utilises.reduce(math.max) + pas;
    if (n > m.max) {
      for (double k = m.max; k >= m.min; k -= pas) {
        if (!utilises.contains(double.parse(k.toStringAsFixed(4)))) {
          n = k;
          break;
        }
      }
    }
    modifier(() {
      seuils.add(
        Seuil(
          nombre(double.parse(n.toStringAsFixed(4))),
          '',
          seuils.lastOrNull?.encre == Encre.rouge ? Encre.orange : Encre.rouge,
          cran: m == Mesure.regime
              ? 5
              : const [Mesure.huile, Mesure.eau, Mesure.admission].contains(m)
              ? 0
              : 2,
        ),
      );
      selection(seuils.length - 1);
    });
  }

  static const gap = SizedBox(height: 13);
  static const petit = SizedBox(height: 7);
  Widget titre(String t) => Text(
    t,
    style: TextStyle(color: p.onSurfaceVariant, fontSize: 14, fontWeight: FontWeight.w500),
  );
  Widget section(String t, Widget action) =>
      MediaQuery.sizeOf(context).width < 360 && t == 'Son du seuil'
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            petit,
            Text(t, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            action,
          ],
        )
      : Row(
          children: [
            Expanded(
              child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            ),
            action,
          ],
        );
  Widget boite(Widget enfant, {bool choisi = false}) => DecoratedBox(
    decoration: BoxDecoration(
      color: choisi ? Color.alphaBlend(p.primary.withAlpha(28), p.surface) : p.surface,
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: choisi ? p.primary : p.outlineVariant),
    ),
    child: Material(type: MaterialType.transparency, child: enfant),
  );
  Widget ligne(List<Widget> enfants, {double espace = 8}) => Row(
    children: [
      for (final (i, w) in enfants.indexed) ...[
        if (i > 0) SizedBox(width: espace),
        Expanded(child: w),
      ],
    ],
  );
  Widget choix(
    String nom,
    bool actif,
    VoidCallback clic, {
    Color? point,
    IconData? icone,
    Key? cle,
  }) {
    final couleur = actif ? p.primary : p.onSurface;
    return Semantics(
      selected: actif,
      child: boite(
        TextButton(
          key: cle,
          style: TextButton.styleFrom(
            foregroundColor: couleur,
            minimumSize: const Size(0, 48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          ),
          onPressed: clic,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (point != null) ...[
                  Icon(Icons.circle, size: 10, color: point),
                  const SizedBox(width: 6),
                ],
                if (icone != null) ...[Icon(icone, size: 16), const SizedBox(width: 5)],
                Text(nom, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ),
        choisi: actif,
      ),
    );
  }

  Widget liste<T>(
    T valeur,
    Iterable<T> options,
    String Function(T) nom,
    ValueChanged<T> choisir, {
    Color Function(T)? teinte,
    Key? cle,
  }) {
    return boite(
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            key: cle,
            isExpanded: true,
            value: valeur,
            dropdownColor: p.surface,
            borderRadius: BorderRadius.circular(14),
            icon: Icon(Icons.keyboard_arrow_down, color: p.onSurfaceVariant),
            items: [
              for (final v in options)
                DropdownMenuItem(
                  value: v,
                  child: Row(
                    children: [
                      if (teinte != null) ...[
                        Icon(Icons.circle, size: 15, color: teinte(v)),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(nom(v), style: const TextStyle(fontSize: 16)),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            onChanged: (v) {
              if (v != null) modifier(() => choisir(v));
            },
          ),
        ),
      ),
    );
  }

  Widget champ(String id, String valeur, ValueChanged<String> saisir, {bool texte = false}) =>
      TextFormField(
        key: ValueKey(id),
        initialValue: valeur,
        maxLength: texte ? 32 : null,
        keyboardType: texte
            ? TextInputType.text
            : const TextInputType.numberWithOptions(signed: true, decimal: true),
        decoration: InputDecoration(
          counterText: '',
          filled: true,
          fillColor: p.surface,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          hintText: texte ? 'Ex. Huile chaude' : null,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide(color: p.outlineVariant),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide(color: p.primary),
          ),
        ),
        onChanged: (v) => modifier(() => saisir(v)),
      );
  Widget echelleChamp(bool debut) {
    final unite = m.unite.isEmpty ? '' : ' · ${m.unite}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        titre((debut ? 'Borne basse' : 'Borne haute') + unite),
        petit,
        champ('${debut ? "bas" : "haut"}-$revision', debut ? bas : haut, (v) {
          if (debut) {
            bas = v;
          } else {
            haut = v;
          }
          final lo = lire(bas), hi = lire(haut);
          if (lo != null && hi != null && lo < hi && (hi - lo).isFinite) {
            b.bas = lo;
            b.haut = hi;
          }
        }),
      ],
    );
  }

  Widget apparence() {
    final formes = styles.keys.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        titre('Forme'),
        petit,
        for (int i = 0; i < 6; i += 2) ...[
          if (i > 0) petit,
          ligne([
            for (final r in formes.skip(i).take(2))
              choix(
                styles[r]!,
                r == b.rendu,
                () => modifier(() {
                  b.rendu = r;
                  if (r == Rendu.valeur && a.cible == Cible.jauge) a.cible = Cible.ensemble;
                  actualiserTailles();
                }),
              ),
          ]),
        ],
        if (widget.grille != null) ...[
          gap,
          titre('Taille · lignes × colonnes en portrait'),
          petit,
          if (tailles.isNotEmpty)
            liste(
              taille,
              tailles,
              (f) => '${f.$1} × ${f.$2}',
              (v) => taille = v,
              cle: const ValueKey('tailles'),
            )
          else
            Text(
              'Aucun format libre. Réduis une tuile ou agrandis la grille.',
              style: TextStyle(color: p.error),
            ),
        ],
        gap,
        section(
          'Échelle d’affichage',
          TextButton(
            onPressed: () => modifier(() {
              b.bas = m.min;
              b.haut = m.max;
              echelle();
            }),
            child: const Text('Par défaut'),
          ),
        ),
        ligne([echelleChamp(true), echelleChamp(false)], espace: 12),
        if (b.rendu != Rendu.valeur) ...[
          gap,
          titre('Appliquer les couleurs à'),
          petit,
          ligne([
            for (final c in Cible.values)
              choix(
                const ['Valeur', 'Jauge', 'Les deux'][c.index],
                a.cible == c,
                () => modifier(() => a.cible = c),
                cle: ValueKey(c),
              ),
          ]),
        ],
      ],
    );
  }

  Widget palette(Encre v, ValueChanged<Encre> fn) =>
      liste(v, Encre.values, (e) => e.nom, fn, teinte: (e) => e.couleur(p));
  Widget alertes() {
    final unite = m.unite.isEmpty ? '' : ' ${m.unite}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        section(
          seuils.isEmpty
              ? 'Aucun seuil'
              : seuils.length == 1
              ? '1 seuil'
              : 'Seuil à régler',
          TextButton.icon(
            onPressed: ajouterSeuil,
            icon: const Icon(Icons.add, size: 19),
            label: const Text('Ajouter un seuil'),
          ),
        ),
        if (seuils.isNotEmpty) ...[
          if (seuils.length > 1)
            LayoutBuilder(
              builder: (_, c) {
                final largeur =
                    (c.maxWidth - 8 * (math.min(3, seuils.length) - 1)) /
                    math.min(3, seuils.length);
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (i, seuil) in seuils.indexed)
                      SizedBox(
                        width: largeur,
                        child: choix(
                          '${seuil.texte.isEmpty ? "—" : seuil.texte}$unite',
                          zone == i,
                          () => modifier(() => selection(i)),
                          point: seuil.encre.couleur(p),
                        ),
                      ),
                  ],
                );
              },
            ),
          gap,
          boite(
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  section(
                    'Son du seuil',
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        titre('Bip au passage'),
                        const SizedBox(width: 6),
                        Switch(value: s.bip, onChanged: (v) => modifier(() => s.bip = v)),
                      ],
                    ),
                  ),
                  ligne([
                    for (final son in Son.values)
                      choix(
                        son.nom,
                        s.son == son,
                        () {
                          modifier(() => s.son = son);
                          unawaited(widget.jouer(son));
                        },
                        icone: const [
                          Icons.volume_down_outlined,
                          Icons.notifications_none,
                          Icons.campaign_outlined,
                        ][son.index],
                        cle: ValueKey(son),
                      ),
                  ]),
                  petit,
                  titre(
                    '${const ["Bip court", "Bip aigu", "Bip fort et tenu"][s.son.index]} · ${s.son.hz} Hz · ${s.son.ms} ms',
                  ),
                  if (s.bip) ...[
                    petit,
                    Row(
                      children: [
                        titre('Rappel'),
                        const SizedBox(width: 12),
                        Expanded(
                          child: liste(
                            s.rappel,
                            const [0, 5, 10, 15, 30, 60, 120, 300],
                            (v) => v == 0
                                ? 'Bip unique'
                                : v < 60
                                ? 'Toutes les $v s'
                                : v == 60
                                ? 'Chaque minute'
                                : 'Toutes les ${v ~/ 60} min',
                            (v) => s.rappel = v,
                            cle: const ValueKey('rappel'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          petit,
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              titre('Dès ce seuil$unite'),
              TextButton.icon(
                onPressed: () => modifier(() {
                  seuils.removeAt(zone);
                  selection(math.max(0, math.min(zone, seuils.length - 1)));
                }),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Supprimer le seuil'),
              ),
            ],
          ),
          KeyedSubtree(
            key: ObjectKey(s),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ligne([
                  champ('seuil', s.texte, (v) => s.texte = v),
                  palette(s.encre, (v) => s.encre = v),
                ]),
                gap,
                titre('Nom du seuil'),
                petit,
                liste<int>(
                  libre ? 4 : noms.indexOf(s.nom),
                  const [0, 1, 2, 3, 4],
                  (i) => i == 0
                      ? 'Sans nom'
                      : i == 4
                      ? 'Personnalisé…'
                      : noms[i],
                  (i) {
                    if (i != 4) {
                      s.nom = noms[i];
                    } else if (!libre) {
                      s.nom = '';
                    }
                    libre = i == 4;
                  },
                  cle: const ValueKey('nom'),
                ),
                if (libre) ...[petit, champ('libre', s.nom, (v) => s.nom = v, texte: true)],
                gap,
                titre('Clignotement'),
                petit,
                ligne([
                  for (final f in Flash.values)
                    choix(
                      const ['Aucun', '2 s', 'Continu'][f.index],
                      s.flash == f,
                      () => modifier(() {
                        s.flash = f;
                        exemple = 0;
                      }),
                    ),
                ]),
                if (s.flash != Flash.aucun) ...[
                  section(
                    '${const ['Lent', 'Modéré', 'Normal', 'Soutenu', 'Vif', 'Rapide'][s.cran]} · ${nombre(vitesses[s.cran])} Hz',
                    TextButton(
                      onPressed: MediaQuery.disableAnimationsOf(context)
                          ? null
                          : () => modifier(() => exemple++),
                      child: const Text('Aperçu 2 s'),
                    ),
                  ),
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Slider(
                        value: s.cran.toDouble(),
                        min: 0,
                        max: 5,
                        divisions: 5,
                        semanticFormatterCallback: (v) => '${vitesses[v.round()]} Hz',
                        onChanged: (v) => modifier(() {
                          s.cran = v.round();
                          exemple = 0;
                        }),
                      ),
                      if (exemple > 0 && !MediaQuery.disableAnimationsOf(context))
                        Positioned.fill(
                          child: Halo(
                            s.copie()..flash = Flash.bref,
                            s.encre.couleur(p),
                            key: ValueKey(exemple),
                          ),
                        ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final (i, v) in vitesses.indexed)
                        Text(
                          nombre(v),
                          style: TextStyle(
                            color: i == s.cran ? p.primary : p.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          gap,
        ],
        Row(
          children: [
            Expanded(child: titre(seuils.isEmpty ? 'Couleur fixe' : 'Sous le 1er seuil')),
            Expanded(child: palette(a.base, (v) => a.base = v)),
          ],
        ),
        if (a.base == Encre.auto || (seuils.isNotEmpty && s.encre == Encre.auto)) ...[
          petit,
          titre('Auto N/B · Blanc en mode sombre, noir en mode clair.'),
        ],
        if (seuils.isEmpty) ...[gap, titre('Affichage uni · sans clignotement ni bip.')],
        petit,
        TextButton(
          onPressed: () => modifier(() {
            b.alertes = Alertes.initiales(m);
            selection(math.max(0, seuils.length - 1));
          }),
          child: const Text('Alertes par défaut'),
        ),
      ],
    );
  }

  Widget statistiques() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      boite(
        Column(
          children: [
            for (final (i, label) in ['Minimum', 'Moyenne', 'Maximum'].indexed)
              SwitchListTile(
                title: Text(label),
                value: [b.min, b.moy, b.max][i],
                onChanged: (v) => modifier(() {
                  switch (i) {
                    case 0:
                      b.min = v;
                    case 1:
                      b.moy = v;
                    case 2:
                      b.max = v;
                  }
                }),
              ),
          ],
        ),
      ),
      gap,
      titre('Dans cet indicateur, depuis le début de la simulation ou de la connexion.'),
    ],
  );

  Widget actions() => ligne([
    if (origine != null && volet == 0)
      choix('Retirer', false, () {
        widget.grille!.cases.remove(origine);
        widget.fermer();
      }),
    FilledButton(
      onPressed: enregistrer,
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 51),
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      child: Text(
        ajouter ? 'Ajouter' : 'Valider',
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
  ], espace: 12);

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (ok, _) {
      if (!ok) widget.fermer();
    },
    child: LayoutBuilder(
      builder: (_, dim) {
        final fixe = dim.maxHeight >= 440 && MediaQuery.viewInsetsOf(context).bottom == 0;
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 536),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    controller: scroll,
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.only(top: 6, bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  ajouter ? 'Ajouter un indicateur' : 'Régler l’indicateur',
                                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                            TextButton(onPressed: widget.fermer, child: const Text('Annuler')),
                          ],
                        ),
                        petit,
                        Row(
                          children: [
                            Expanded(
                              flex: 42,
                              child: AspectRatio(
                                aspectRatio: 1.55,
                                child: Container(
                                  clipBehavior: Clip.antiAlias,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: p.outlineVariant),
                                    color: p.surface,
                                  ),
                                  child: widget.apercu(b),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 56,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  titre('Mesure'),
                                  petit,
                                  boite(
                                    InkWell(
                                      key: const ValueKey('mesure'),
                                      borderRadius: BorderRadius.circular(13),
                                      onTap: () async {
                                        final v = await choisirMesure(context, widget.profil, m);
                                        if (!mounted || v == null || v == m) return;
                                        modifier(() {
                                          b
                                            ..mesure = v
                                            ..bas = v.min
                                            ..haut = v.max
                                            ..alertes = Alertes.initiales(v);
                                          echelle();
                                          selection(math.max(0, seuils.length - 1));
                                        });
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 14,
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: FittedBox(
                                                alignment: Alignment.centerLeft,
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  m.nom,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w500,
                                                    fontSize: 16,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            Icon(Icons.search, color: p.onSurfaceVariant, size: 21),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        gap,
                        Container(
                          decoration: BoxDecoration(
                            color: p.outlineVariant.withAlpha(182),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.all(4),
                          child: ligne([
                            for (final (i, nom) in ['Affichage', 'Alertes', 'Stats'].indexed)
                              Semantics(
                                selected: volet == i,
                                child: TextButton(
                                  key: ValueKey('volet$i'),
                                  onPressed: () => basculer(i),
                                  style: TextButton.styleFrom(
                                    backgroundColor: volet == i ? p.surface : Colors.transparent,
                                    foregroundColor: volet == i ? p.primary : p.onSurfaceVariant,
                                    minimumSize: const Size(0, 42),
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    padding: EdgeInsets.zero,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                  ),
                                  child: Text(
                                    nom,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                          ], espace: 3),
                        ),
                        if (erreur.isNotEmpty) ...[
                          gap,
                          Text(erreur, style: TextStyle(color: p.error)),
                        ],
                        gap,
                        switch (volet) {
                          0 => apparence(),
                          1 => alertes(),
                          _ => statistiques(),
                        },
                        if (!fixe) ...[gap, actions()],
                      ],
                    ),
                  ),
                ),
                if (fixe)
                  Padding(padding: const EdgeInsets.only(top: 8, bottom: 9), child: actions()),
              ],
            ),
          ),
        );
      },
    ),
  );
}
