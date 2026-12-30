import 'package:material_ui/material_ui.dart';

// Atelier hors ligne. Cette classe ne connaît ni le boîtier ni le protocole OBD.
class Lecture {
  final DateTime date;
  final bool voyant;
  final String vehicule;
  final String? code;
  final String? libelle;
  final String? instantane;
  Lecture(this.voyant, this.vehicule, {DateTime? horodatage})
    : date = horodatage ?? DateTime.now(),
      code = voyant ? 'P0351' : null,
      libelle = voyant ? 'Circuit primaire ou secondaire de la bobine d’allumage A' : null,
      instantane = voyant ? '3 240 tr/min · 76 km/h · eau 89 °C · admission 28 °C' : null;
}

class Rapport {
  final Lecture origine;
  Lecture? verification;
  Rapport(this.origine);
}

class MoteurDemo {
  final String vehicule;
  MoteurDemo([this.vehicule = 'Toyota GT86 2012']);
  bool voyant = true;
  Lecture? lecture;
  final rapports = <Lecture, Rapport>{};

  Lecture lire() => lecture = Lecture(voyant, vehicule);
  void invalider() => lecture = null;

  bool archiver(Lecture source) {
    if (!identical(source, lecture)) return false;
    rapports.putIfAbsent(source, () => Rapport(source));
    return identical(rapports[source]?.origine, source);
  }

  // La confirmation porte sur une seule lecture et devient caduque au changement d’état.
  bool simulerEffacement(Lecture source, {required bool confirme, required bool autorise}) {
    final rapport = rapports[source];
    if (!confirme ||
        !autorise ||
        rapport == null ||
        !identical(source, lecture) ||
        !voyant ||
        !source.voyant ||
        rapport.verification != null) {
      return false;
    }
    voyant = false;
    rapport.verification = lire();
    return true;
  }
}

String dateRapport(DateTime date) {
  String deux(int n) => n.toString().padLeft(2, '0');
  return '${deux(date.day)}/${deux(date.month)}/${date.year} · '
      '${deux(date.hour)}:${deux(date.minute)}:${deux(date.second)}';
}

class Diagnostic extends StatefulWidget {
  final Future<bool> Function()? sauvegarder;
  final MoteurDemo moteur;
  final bool simulation, enregistrement;
  final bool Function() estArrete;
  final void Function(bool) stationner;
  const Diagnostic({
    super.key,
    required this.moteur,
    this.sauvegarder,
    required this.simulation,
    required this.enregistrement,
    required this.estArrete,
    required this.stationner,
  });
  @override
  State<Diagnostic> createState() => _DiagnosticState();
}

class _DiagnosticState extends State<Diagnostic> {
  MoteurDemo get moteur => widget.moteur;
  bool get pret => widget.simulation && !widget.enregistrement && widget.estArrete();
  String message = '';

  Future<void> demanderEffacement(Lecture source) async {
    if (!pret || !moteur.archiver(source)) {
      setState(() => message = 'Rapport non vérifié. Effacement bloqué.');
      return;
    }
    final sauve = await widget.sauvegarder?.call() ?? true;
    if (!mounted) return;
    if (!sauve) {
      setState(() => message = 'Sauvegarde impossible. Effacement bloqué.');
      return;
    }
    final accord = await showDialog<bool>(
      context: context,
      builder: (dialogue) => AlertDialog(
        title: const Text('Effacer tous les codes effaçables de la simulation ?'),
        content: SingleChildScrollView(
          child: Text(
            '${source.vehicule} · ${source.code} confirmé. Rapport de simulation archivé.\n\n'
            'Sur la voiture, cette action peut supprimer les instantanés et réinitialiser '
            'des autocontrôles. Les codes permanents restent présents. '
            'Effacer les codes ne répare pas la panne.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogue, false), child: const Text('Annuler')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogue, true),
            child: const Text('Confirmer l’effacement simulé'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() {
      if (accord != true) {
        message = 'Annulé. Le rapport et le code sont conservés.';
        return;
      }
      final ok = moteur.simulerEffacement(source, confirme: true, autorise: pret);
      message = ok
          ? 'Effacement simulé vérifié. Rapport initial conservé.'
          : 'État modifié. Recommence la lecture.';
    });
    if (accord == true) await widget.sauvegarder?.call();
  }

  @override
  Widget build(BuildContext context) {
    final lecture = moteur.lecture;
    return Scaffold(
      appBar: AppBar(title: const Text('Diagnostic moteur')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!widget.simulation)
              const Text('Hors ligne · État inconnu. Aucune réponse du calculateur.')
            else if (widget.enregistrement)
              const Text('Arrête d’abord le relevé depuis l’onglet Relevés.')
            else ...[
              Text(
                moteur.voyant ? 'Voyant moteur allumé' : 'Voyant moteur éteint',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (!pret) ...[
                const Text('Passe à l’arrêt simulé pour examiner les défauts du véhicule.'),
                FilledButton(
                  onPressed: () => setState(() => widget.stationner(true)),
                  child: const Text('Simuler l’arrêt'),
                ),
              ] else ...[
                const Text('Contact mis · Moteur coupé · 0 km/h'),
                FilledButton(
                  onPressed: () => setState(() {
                    moteur.lire();
                    message = '';
                  }),
                  child: const Text('Lire les défauts'),
                ),
                if (lecture != null) ...[
                  BlocLecture(lecture),
                  if (!moteur.rapports.containsKey(lecture))
                    OutlinedButton(
                      onPressed: () async {
                        final ok =
                            moteur.archiver(lecture) && (await widget.sauvegarder?.call() ?? true);
                        if (mounted) {
                          setState(
                            () => message = ok ? 'Rapport conservé.' : 'Sauvegarde impossible.',
                          );
                        }
                      },
                      child: const Text('Enregistrer le rapport'),
                    ),
                  if (lecture.voyant)
                    OutlinedButton(
                      onPressed: () => demanderEffacement(lecture),
                      child: const Text('Simuler l’effacement'),
                    ),
                ],
                if (message.isNotEmpty) Text(message),
                TextButton(
                  onPressed: () {
                    widget.stationner(false);
                    Navigator.pop(context);
                  },
                  child: const Text('Reprendre la route simulée'),
                ),
              ],
            ],
            const Divider(),
            const Text('Atelier hors ligne. Aucune commande envoyée à la voiture.'),
            TextButton(
              onPressed: () => voirRapports(context, moteur),
              child: const Text('Rapports de diagnostic'),
            ),
          ],
        ),
      ),
    );
  }
}

class BlocLecture extends StatelessWidget {
  final Lecture lecture;
  const BlocLecture(this.lecture, {super.key});
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(lecture.vehicule),
          Text(dateRapport(lecture.date)),
          Text(lecture.voyant ? 'Voyant allumé' : 'Voyant éteint'),
          if (lecture.code != null)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('${lecture.code} · Confirmé'),
              subtitle: Text(lecture.libelle!),
              children: [
                Text('Instantané fictif · ${lecture.instantane}'),
                const Text('Vérifier le connecteur, le faisceau, l’alimentation ou la bobine.'),
              ],
            )
          else
            const Text('Aucun code lu'),
          const Text('En attente · 0      Permanents · 0'),
        ],
      ),
    ),
  );
}

void voirRapports(BuildContext context, MoteurDemo moteur) {
  Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('Rapports de diagnostic')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('Rapports simulés · Historique local'),
              if (moteur.rapports.isEmpty) const Text('Aucun rapport'),
              for (final r in moteur.rapports.values.toList().reversed) ...[
                BlocLecture(r.origine),
                if (r.verification != null)
                  Text(
                    'Après effacement simulé · ${dateRapport(r.verification!.date)} · Voyant éteint, aucun code lu',
                  ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
