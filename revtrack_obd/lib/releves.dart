import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'affichage.dart';
import 'catalogue.dart';
import 'diagnostic.dart' show dateRapport;
import 'mesures.dart';

const suggestions = {
  'Températures': [Mesure.huile, Mesure.eau, Mesure.admission],
  'Mélange': [Mesure.regime, Mesure.lambda, Mesure.afr, Mesure.charge, Mesure.court, Mesure.long],
  'Moteur': [Mesure.regime, Mesure.vitesse, Mesure.charge],
};

class Session {
  final List<Mesure> choix;
  final DateTime debut;
  String? fichier;
  final temps = <double>[];
  final points = <Echantillon>[];
  final Profil profil;
  Session(this.choix, this.profil, {DateTime? date}) : debut = date ?? DateTime.now();

  void ajouter(Echantillon valeurs) {
    temps.add(DateTime.now().difference(debut).inMilliseconds / 1000);
    final valides = profil.filtrer(valeurs);
    points.add({
      for (final m in choix)
        if (valides[m] != null) m: valides[m]!,
    });
  }

  String csv() {
    final lignes = <String>[
      [
        'source',
        'modele',
        'debut',
        'temps_s',
        for (final m in choix) '${m.nom} (${m.unite})',
      ].join(';'),
    ];
    for (var i = 0; i < points.length; i++) {
      lignes.add(
        [
          'Simulation',
          profil.titre,
          debut.toIso8601String(),
          temps[i].toStringAsFixed(3).replaceAll('.', ','),
          for (final m in choix) points[i][m] == null ? '' : m.format(points[i][m]),
        ].join(';'),
      );
    }
    return lignes.join('\n');
  }
}

class Releves {
  final Profil profil;
  Releves([this.profil = Profil.gt86]);
  late final choix = groupes.values.first.toSet();
  late final groupes = <String, List<Mesure>>{
    for (final e in suggestions.entries)
      if ((e.key != "Mélange" || profil.mesures.contains(Mesure.lambda)) &&
          e.value.where(profil.mesures.contains).length >= 2)
        e.key: e.value.where(profil.mesures.contains).toList(),
  };
  final historique = <Session>[];
  Session? cours;
  void demarrer(Echantillon mesures) {
    if (cours != null || choix.isEmpty || mesures.isEmpty) return;
    final valides = profil.filtrer(mesures);
    if (!choix.every(valides.containsKey)) return;
    cours = Session(choix.toList(), profil)..ajouter(valides);
  }

  void arreter() {
    if (cours == null) return;
    historique.insert(0, cours!);
    cours = null;
  }
}

class PageReleves extends StatefulWidget {
  final Releves carnet;
  final Telemetrie donnees;
  final VoidCallback? sauvegarder;
  const PageReleves(this.carnet, this.donnees, {super.key, this.sauvegarder});
  @override
  State<PageReleves> createState() => _PageRelevesState();
}

class _PageRelevesState extends State<PageReleves> {
  Session? consultation;
  int curseur = 0;
  String recherche = "";
  Categorie? categorie;

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).colorScheme;
    final carnet = widget.carnet;
    final session = carnet.cours ?? consultation;
    final enCours = carnet.cours != null;
    if (session == null) {
      final mesures = carnet.profil.rechercher(recherche, categorie: categorie);
      final pret =
          widget.donnees.simulation &&
          carnet.choix.isNotEmpty &&
          carnet.choix.every(widget.donnees.valeurs.containsKey);
      return ListView(
        children: [
          Text('Nouveau relevé', style: Theme.of(context).textTheme.titleLarge),
          if (widget.donnees.simulation) ...[
            Text('Suggestions · ${carnet.profil.nom}'),
            Wrap(
              spacing: 6,
              children: [
                for (final groupe in carnet.groupes.entries)
                  ChoiceChip(
                    label: Text(groupe.key),
                    selected:
                        groupe.value.length == carnet.choix.length &&
                        carnet.choix.containsAll(groupe.value),
                    onSelected: (_) => setState(() {
                      carnet.choix
                        ..clear()
                        ..addAll(groupe.value);
                      widget.sauvegarder?.call();
                    }),
                  ),
              ],
            ),
          ],
          FilledButton.icon(
            icon: const Icon(Icons.fiber_manual_record, size: 15),
            label: const Text('Démarrer le relevé'),
            onPressed: !pret
                ? null
                : () => setState(() {
                    recherche = '';
                    categorie = null;
                    carnet.demarrer(widget.donnees.valeurs);
                  }),
          ),
          if (!widget.donnees.simulation) const Text('Hors ligne · Aucun flux de données'),
          if (widget.donnees.simulation) ...[
            const SizedBox(height: 10),
            ChampRecherche((v) => setState(() => recherche = v)),
            FiltreCategorie(carnet.profil, categorie, (c) => setState(() => categorie = c)),
            Text(
              '${carnet.choix.length} ${carnet.choix.length > 1 ? "sélectionnées" : "sélectionnée"} · ${mesures.length} ${mesures.length > 1 ? "résultats" : "résultat"}',
              style: TextStyle(color: p.onSurfaceVariant, fontSize: 13),
            ),
            if (mesures.isEmpty) const ListTile(title: Text('Aucune mesure trouvée')),
            for (final m in mesures)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(m.nom),
                subtitle: m == Mesure.afr ? Text(m.origineDemo) : null,
                secondary: Text(m.unite),
                value: carnet.choix.contains(m),
                onChanged: (oui) => setState(() {
                  if (oui == true) {
                    carnet.choix.add(m);
                  } else {
                    carnet.choix.remove(m);
                  }
                  widget.sauvegarder?.call();
                }),
              ),
          ],
          Text('Historique', style: Theme.of(context).textTheme.titleMedium),
          for (final item in carnet.historique)
            ListTile(
              title: Text(
                '${dateRapport(item.debut)} · Simulation · ${item.temps.last.toStringAsFixed(1)} s',
              ),
              subtitle: Text(item.choix.map((m) => m.nom).join(' · ')),
              onTap: () => setState(() {
                consultation = item;
                curseur = 0;
              }),
            ),
        ],
      );
    }
    final i = enCours ? session.temps.length - 1 : curseur;
    return ListView(
      children: [
        if (enCours)
          FilledButton.icon(
            onPressed: () => setState(() {
              consultation = session;
              curseur = i;
              carnet.arreter();
              widget.sauvegarder?.call();
            }),
            icon: const Icon(Icons.stop),
            label: const Text('Arrêter et conserver'),
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: () => setState(() => consultation = null),
                child: const Text('Retour'),
              ),
              TextButton(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: session.csv()));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(const SnackBar(content: Text('CSV copié')));
                  }
                },
                child: const Text('Copier le CSV'),
              ),
            ],
          ),
        Text('Simulation · ${session.temps[i].toStringAsFixed(2)} s'),
        if (!enCours && session.temps.length > 1)
          Slider(
            value: i.toDouble(),
            max: session.temps.length - 1.0,
            onChanged: (v) => setState(() => curseur = v.round()),
          ),
        for (final m in session.choix) courbe(session, m, i, p),
        const Text('Seuls les relevés arrêtés et conservés sont sauvegardés sur cet appareil.'),
      ],
    );
  }

  Widget courbe(Session session, Mesure m, int i, ColorScheme p) {
    final valeurs = session.points.map((a) => a[m] ?? double.nan).toList();
    final bilan = Bilan.calculer(valeurs);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${m.nom} · ${m.format(session.points[i][m])} ${m.unite}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (bilan != null) ...[
              SizedBox(
                height: 76,
                child: CustomPaint(
                  painter: Trace(valeurs, bilan.min, bilan.max, p.primary, indice: i),
                ),
              ),
              Wrap(
                spacing: 12,
                children: [
                  Text('Min. ${m.format(bilan.min)}'),
                  Text('Moy. ${m.format(bilan.moyenne)}'),
                  Text('Max. ${m.format(bilan.max)}'),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
