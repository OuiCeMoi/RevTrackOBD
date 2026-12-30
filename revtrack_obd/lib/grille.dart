part of 'affichage.dart';

// Les coordonnées sont toujours stockées en portrait, en lignes × colonnes.
// En paysage, seule la projection des cellules change.
typedef Format = (int, int);
List<Format> formats(Rendu style) => switch (style) {
  Rendu.cadran => [(2, 2), (3, 3), (4, 4)],
  Rendu.barre => [(1, 2), (1, 3), (1, 4), (2, 2), (2, 3), (2, 4)],
  Rendu.verticale => [(2, 1), (3, 1), (4, 1), (3, 2), (4, 2)],
  Rendu.courbe => [(2, 2), (1, 2), (1, 3), (1, 4), (2, 3), (2, 4), (3, 3), (3, 4), (4, 4)],
  _ => [(2, 2), (1, 2), (1, 3), (1, 4), (2, 3), (2, 4), (3, 3), (4, 4)],
};

class Placement {
  final Bloc bloc;
  Format taille;
  int x, y;
  Placement(this.bloc, this.taille, this.x, this.y);
  int get h => taille.$1;
  int get w => taille.$2;
  bool contient(int col, int ligne) => col >= x && col < x + w && ligne >= y && ligne < y + h;
}

class Grille {
  int lignes = 6;
  final List<Placement> cases = [];
  Bloc grand;
  final List<Bloc> auxiliaires = [];
  bool dejaConvertie = false;

  // Une conversion est préparée sur une copie de la grille. Les mêmes
  // indicateurs voyagent avec leurs couleurs, stats et alertes.
  bool changerFormat(int rangs, Profil profil) {
    if (rangs == lignes) return true;
    final autre = Grille(profil)..lignes = rangs;
    autre.cases.addAll(cases);
    var principal = grand;
    var extras = auxiliaires.toList();
    if (lignes == 4) {
      for (final b in [grand, ...auxiliaires]) {
        final f = b.rendu == Rendu.barre
            ? (1, 4)
            : b.rendu == Rendu.verticale
            ? (3, 1)
            : b.rendu == Rendu.valeur
            ? (1, 2)
            : (2, 2);
        autre.cases.add(Placement(b, f, 0, 0));
      }
    } else if (rangs == 4) {
      final items = autre.cases;
      extras = extras.where((b) => items.any((c) => c.bloc == b)).toList();
      items.removeWhere((c) => extras.contains(c.bloc));
      final candidat =
          items.where((c) => c.bloc == grand).firstOrNull ??
          items.where((c) => c.bloc.rendu == Rendu.cadran).firstOrNull ??
          items.firstOrNull;
      if (candidat != null) {
        principal = candidat.bloc;
        items.remove(candidat);
      } else if (dejaConvertie) {
        principal = Bloc(profil.mesures.first, rendu: Rendu.cadran);
      }
    }
    if (!autre.organiser(rangs)) return false;
    lignes = rangs;
    grand = principal;
    dejaConvertie = true;
    auxiliaires
      ..clear()
      ..addAll(extras);
    cases
      ..clear()
      ..addAll(autre.cases);
    return true;
  }

  Grille.secondaires(List<Mesure> mesures) : grand = Bloc(mesures.first) {
    lignes = 4;
    for (final (i, m) in mesures.indexed) {
      cases.add(Placement(Bloc(m), (2, 2), i % 2 * 2, i ~/ 2 * 2));
    }
  }

  Grille(Profil profil, {bool exemple = false})
    : grand = Bloc(profil.mesures.first, rendu: Rendu.cadran, min: true, moy: true, max: true) {
    if (!exemple) return;
    final simple = profil.generique;
    cases.addAll([
      Placement(
        Bloc(profil.mesures.first, rendu: Rendu.cadran, min: true, moy: true, max: true),
        (3, 3),
        0,
        0,
      ),
      Placement(
        Bloc(simple ? Mesure.admission : Mesure.eau, rendu: Rendu.verticale, min: true, max: true),
        (3, 1),
        3,
        0,
      ),
      Placement(Bloc(Mesure.regime, rendu: Rendu.barre), (1, 4), 0, 3),
      Placement(
        Bloc(simple ? Mesure.vitesse : Mesure.admission, rendu: Rendu.valeur),
        (1, 2),
        0,
        4,
      ),
      Placement(Bloc(simple ? Mesure.charge : Mesure.lambda, rendu: Rendu.valeur), (1, 2), 2, 4),
      Placement(Bloc(Mesure.regime), (1, 4), 0, 5),
    ]);
  }

  bool deplacer(Bloc b, int x, int y) {
    final a = cases.firstWhere((e) => e.bloc == b);
    if (x < 0 || y < 0 || x + a.w > 4 || y + a.h > lignes) return false;
    final touches = cases
        .where((e) => e != a && x < e.x + e.w && x + a.w > e.x && y < e.y + e.h && y + a.h > e.y)
        .toList();
    if (touches.isNotEmpty) {
      final autre = touches.first;
      if (touches.length != 1 || autre.x != x || autre.y != y || a.taille != autre.taille) {
        return false;
      }
      autre
        ..x = a.x
        ..y = a.y;
    }
    a
      ..x = x
      ..y = y;
    return true;
  }

  // Construction sur une copie. Une demande impossible ne modifie rien.
  bool organiser(int rangs, {bool essaiSeul = false, Bloc? cible, Format? taille, int? x, int? y}) {
    if (!const [4, 6, 8].contains(rangs)) return false;
    final essai = [
      for (final c in cases) Placement(c.bloc, c.bloc == cible ? taille! : c.taille, c.x, c.y),
      if (cible != null && !cases.any((c) => c.bloc == cible))
        Placement(cible, taille!, x ?? 0, y ?? 0),
    ];
    if (essai.fold<int>(0, (n, c) => n + c.w * c.h) > rangs * 4) return false;
    final ordre = [...essai]..sort((a, b) => b.w * b.h - a.w * a.h);
    int masque(Placement c, int x, int y) {
      final trait = (1 << c.w) - 1;
      int bits = 0;
      for (int i = 0; i < c.h; i++) {
        bits |= trait << ((y + i) * 4 + x);
      }
      return bits;
    }

    // Essayer d'abord sans déplacer les autres indicateurs.
    bool placer(bool garder) {
      int essais = 0;
      final visites = <(int, int)>{};
      bool chercher(int i, int occupe) {
        if (i == ordre.length) return true;
        if (++essais > 16000 || !visites.add((i, occupe))) return false;
        final c = ordre[i];
        final positions = <(int, int)>{
          (c.x, c.y),
          if (!garder || c.bloc == cible)
            for (int j = 0; j <= rangs - c.h; j++)
              for (int k = 0; k <= 4 - c.w; k++) (k, j),
        };
        for (final (col, ligne) in positions) {
          if (col < 0 || ligne < 0 || col + c.w > 4 || ligne + c.h > rangs) continue;
          final zone = masque(c, col, ligne);
          if (zone & occupe != 0) continue;
          if (chercher(i + 1, occupe | zone)) {
            c
              ..x = col
              ..y = ligne;
            return true;
          }
        }
        return false;
      }

      return chercher(0, 0);
    }

    if (!placer(true) && !placer(false)) return false;
    if (essaiSeul) return true;
    lignes = rangs;
    cases
      ..clear()
      ..addAll(essai);
    return true;
  }
}

class PagesPerso {
  int active = 0;
  final List<Grille> grilles;
  PagesPerso(Profil profil) : grilles = [Grille(profil, exemple: true)];
  Grille get grille => grilles[active];
}

class Plan extends StatelessWidget {
  final Grille grille;
  final bool edition, paysage;
  final Widget Function(Bloc, bool) dessiner;
  final void Function(int, int) ajouter;
  final VoidCallback actualiser;
  const Plan({
    super.key,
    required this.grille,
    required this.edition,
    required this.paysage,
    required this.dessiner,
    required this.ajouter,
    required this.actualiser,
  });
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      const espace = 6.0;
      final dx = (c.maxWidth + espace) / (paysage ? grille.lignes : 4);
      final dy = (c.maxHeight + espace) / (paysage ? 4 : grille.lignes);
      Rect rect(int x, int y, int w, int h) => Rect.fromLTWH(
        (paysage ? y : x) * dx,
        (paysage ? x : y) * dy,
        (paysage ? h : w) * dx - espace,
        (paysage ? w : h) * dy - espace,
      );
      Widget carte(Placement item) {
        final t = dessiner(item.bloc, paysage);
        if (!edition) return t;
        final taille = rect(item.x, item.y, item.w, item.h).size;
        return LongPressDraggable<Bloc>(
          data: item.bloc,
          feedback: Material(
            type: MaterialType.transparency,
            child: SizedBox.fromSize(
              size: taille,
              child: Opacity(opacity: .85, child: dessiner(item.bloc, paysage)),
            ),
          ),
          childWhenDragging: Opacity(opacity: .25, child: t),
          child: t,
        );
      }

      final plan = Stack(
        fit: StackFit.expand,
        children: [
          if (edition)
            for (int y = 0; y < grille.lignes; y++)
              for (int x = 0; x < 4; x++)
                if (!grille.cases.any((e) => e.contient(x, y)))
                  Positioned.fromRect(
                    rect: rect(x, y, 1, 1),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => ajouter(x, y),
                      child: const Icon(Icons.add, size: 20),
                    ),
                  ),
          if (!edition && grille.cases.isEmpty)
            const Center(child: Text('Appuie sur Modifier pour ajouter une mesure.')),
          for (final e in grille.cases)
            Positioned.fromRect(
              key: ObjectKey(e.bloc),
              rect: rect(e.x, e.y, e.w, e.h),
              child: carte(e),
            ),
        ],
      );
      if (!edition) return plan;
      return DragTarget<Bloc>(
        onAcceptWithDetails: (d) {
          final local = (context.findRenderObject()! as RenderBox).globalToLocal(d.offset);
          final x = (local.dx / dx).round(), y = (local.dy / dy).round();
          if (grille.deplacer(d.data, paysage ? y : x, paysage ? x : y)) {
            actualiser();
          } else {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                const SnackBar(content: Text('Emplacement occupé ou hors de la grille.')),
              );
          }
        },
        builder: (_, _, _) => plan,
      );
    },
  );
}
