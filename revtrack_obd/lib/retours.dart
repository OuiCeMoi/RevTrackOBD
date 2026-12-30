import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'mesures.dart';

// Le numéro de l'atelier est indépendant des notes. Une correction peut
// changer ce numéro sans ajouter d'entrée dans le journal public.
const versionAtelier = 'Atelier 03';
const notesPubliees = [
  (
    'Atelier 03',
    '29 décembre 2026',
    'Garage et sauvegarde locale',
    [
      'Retrouve tes pages, tes alertes et tes relevés terminés après fermeture.',
      'Filtre les mesures par catégorie dans les widgets, le véhicule et les relevés.',
      'Teste la pression de suralimentation sur le profil Démo turbo.',
    ],
  ),
  (
    'Atelier 02.2',
    '29 décembre 2026',
    'Mesures et véhicules',
    [
      'Recherche une mesure par nom, unité ou abréviation.',
      'La charge moteur remplace le rapport estimé dans Sport.',
      'Ajoute une voiture avec un profil de simulation pour la session.',
    ],
  ),
  (
    'Atelier 02.1',
    '29 décembre 2026',
    'Personnaliser un indicateur',
    [
      'L’engrenage réunit l’aperçu, l’affichage, les alertes et les statistiques.',
      'Adapte aussi la grille des vues Route et Sport avec le menu Page.',
      'Choisis un son par seuil et son délai de rappel. Les bips sont désactivés par défaut.',
    ],
  ),
  (
    'Atelier 02',
    '29 décembre 2026',
    'Des instruments plus lisibles',
    [
      'Le cadran, les chiffres et les statistiques s’adaptent à chaque bloc.',
      'Crée des pages Perso, redimensionne les instruments et ajuste les seuils visuels.',
      'Choisis la GT86, la BRZ ou le profil OBD standard dans Véhicule.',
      'Retrouve les notes hors ligne et prépare un retour dans Réglages.',
    ],
  ),
  (
    'Atelier 01',
    '28 décembre 2026',
    'Premiers essais sur la GT86 virtuelle',
    [
      'Affichages Route, Sport et Perso en portrait et paysage.',
      'Relevés manuels, graphiques et diagnostic simulé.',
    ],
  ),
];

class Journal extends StatelessWidget {
  const Journal({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mises à jour')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'RevTrack OBD · $versionAtelier',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          for (final (numero, date, titre, lignes) in notesPubliees)
            Card(
              margin: const EdgeInsets.only(bottom: 14),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$numero   ·   $date',
                      style: TextStyle(color: Theme.of(context).colorScheme.primary),
                    ),
                    const SizedBox(height: 8),
                    Text(titre, style: Theme.of(context).textTheme.titleMedium),
                    for (final ligne in lignes)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('•   '),
                            Expanded(child: Text(ligne)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

const sujets = {
  'Ajout': 'Quelle fonction aimerais-tu ajouter ?',
  'Modification': 'Que changerais-tu et pourquoi ?',
  'Bug': 'Que faisais-tu et que s’est-il passé ?',
  'Compatibilité': 'Quel équipement utilises-tu et quelle difficulté rencontres-tu ?',
  'Avis général': 'Qu’est-ce qui te plaît ou te gêne ?',
  'Autre': 'Que souhaites-tu nous dire ?',
};

class Brouillon {
  String sujet = 'Ajout', message = '', pseudo = '';
  Profil? joint;
  String texte() => [
    'RevTrack OBD · $versionAtelier',
    sujet,
    if (joint != null) 'Véhicule · ${joint!.nom} · ${joint!.detail}',
    '',
    message.trim(),
    if (pseudo.trim().isNotEmpty) '\n— ${pseudo.trim()}',
  ].join('\n');
}

class Retour extends StatefulWidget {
  final Brouillon brouillon;
  final Profil profil;
  const Retour(this.brouillon, this.profil, {super.key});
  @override
  State<Retour> createState() => _RetourState();
}

class _RetourState extends State<Retour> {
  Brouillon get b => widget.brouillon;
  Future<void> copier() async {
    if (b.message.trim().isEmpty) return;
    final messager = ScaffoldMessenger.of(context);
    try {
      await Clipboard.setData(ClipboardData(text: b.texte()));
      if (!mounted) return;
      messager.showSnackBar(
        const SnackBar(content: Text('Retour copié. Tu peux le coller dans un message.')),
      );
    } on PlatformException {
      if (!mounted) return;
      messager.showSnackBar(
        const SnackBar(content: Text('Copie impossible. Sélectionne le texte dans l’aperçu.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Faire un retour')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('RevTrack OBD · $versionAtelier'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final sujet in sujets.keys)
                ChoiceChip(
                  label: Text(sujet),
                  selected: b.sujet == sujet,
                  onSelected: (_) => setState(() => b.sujet = sujet),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(sujets[b.sujet]!, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: b.message,
            minLines: 3,
            maxLines: 8,
            maxLength: 3000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Message', border: OutlineInputBorder()),
            onChanged: (v) => setState(() => b.message = v),
          ),
          TextFormField(
            initialValue: b.pseudo,
            maxLength: 60,
            decoration: const InputDecoration(
              labelText: 'Prénom ou pseudo (facultatif)',
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => setState(() => b.pseudo = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Joindre le profil du véhicule'),
            subtitle: Text('${widget.profil.nom} · ${widget.profil.detail}'),
            value: b.joint == widget.profil,
            onChanged: (v) => setState(() => b.joint = v ? widget.profil : null),
          ),
          const Text(
            'Aucun envoi automatique. Le brouillon reste disponible jusqu’à la fermeture de l’application.',
          ),
          const SizedBox(height: 14),
          if (b.message.trim().isNotEmpty)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Aperçu du retour'),
              children: [Align(alignment: Alignment.centerLeft, child: SelectableText(b.texte()))],
            ),
          FilledButton.icon(
            onPressed: b.message.trim().isEmpty ? null : copier,
            icon: const Icon(Icons.copy),
            label: const Text('Copier le retour'),
          ),
        ],
      ),
    ),
  );
}
