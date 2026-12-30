import 'package:material_ui/material_ui.dart';

import 'mesures.dart';

class ChampRecherche extends StatefulWidget {
  final ValueChanged<String> modifier;
  const ChampRecherche(this.modifier, {super.key});
  @override
  State<ChampRecherche> createState() => _ChampRechercheState();
}

class _ChampRechercheState extends State<ChampRecherche> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  final saisie = TextEditingController();
  void changer(String v) {
    setState(() {});
    widget.modifier(v);
  }

  @override
  void dispose() {
    saisie.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = Theme.of(context).colorScheme;
    return TextField(
      controller: saisie,
      autocorrect: false,
      onChanged: changer,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Huile, régime, IAT…',
        labelText: 'Rechercher une mesure',
        labelStyle: TextStyle(color: p.onSurfaceVariant, fontSize: 14),
        prefixIcon: const Icon(Icons.search),
        suffixIcon: saisie.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Effacer la recherche',
                icon: const Icon(Icons.close),
                onPressed: () {
                  saisie.clear();
                  changer('');
                },
              ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.outlineVariant),
        ),
      ),
    );
  }
}

Future<Mesure?> choisirMesure(BuildContext context, Profil profil, Mesure actuelle) =>
    showModalBottomSheet<Mesure>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ListeProfil(profil, actuelle: actuelle),
    );

class ListeProfil extends StatefulWidget {
  final Profil profil;
  final Mesure? actuelle;
  const ListeProfil(this.profil, {this.actuelle, super.key});
  @override
  State<ListeProfil> createState() => _ListeProfilState();
}

class _ListeProfilState extends State<ListeProfil> {
  String filtre = '';
  Categorie? categorie;
  @override
  Widget build(BuildContext context) {
    final items = widget.profil.rechercher(filtre, categorie: categorie);
    final choisir = widget.actuelle != null;
    final recherche = ChampRecherche((v) => setState(() => filtre = v));
    final liste = <Widget>[
      FiltreCategorie(widget.profil, categorie, (v) => setState(() => categorie = v)),
      if (items.isEmpty) const ListTile(title: Text('Aucune mesure trouvée')),
      for (final m in items)
        ListTile(
          key: ValueKey(m),
          contentPadding: const EdgeInsets.symmetric(horizontal: 6),
          selected: widget.actuelle == m,
          title: Text(m.nom),
          subtitle: Text(m.origineDemo),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(m.unite),
              if (m == widget.actuelle) ...[
                const SizedBox(width: 8),
                const Icon(Icons.check, size: 19),
              ],
            ],
          ),
          onTap: choisir ? () => Navigator.pop(context, m) : null,
        ),
    ];
    if (!choisir) return Column(children: [recherche, ...liste]);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 6, 16, MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (_, c) {
            final court = c.maxHeight < 305;
            return SizedBox(
              height: c.maxHeight * (court ? 1 : .82),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!court)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Choisir une mesure',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Fermer',
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  if (c.maxHeight > 170) recherche,
                  Expanded(
                    child: ListView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      children: [if (c.maxHeight <= 170) recherche, ...liste],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class NouveauVehicule extends StatefulWidget {
  final Iterable<Profil> existants;
  const NouveauVehicule(this.existants, {super.key});
  @override
  State<NouveauVehicule> createState() => _NouveauVehiculeState();
}

class _NouveauVehiculeState extends State<NouveauVehicule> {
  String modele = '', annee = '';
  String? erreur;
  void enregistrer() {
    final nom = modele.trim().replaceAll(RegExp(r'\s+'), ' ');
    final date = annee.trim();
    final candidat = Profil.local(nom, date);
    String? probleme;
    if (normaliser(nom).isEmpty || RegExp(r'^[=+@-]|[;"\r\n]').hasMatch(nom)) {
      probleme = 'Indique la marque et le modèle.';
    } else if (date.isNotEmpty && !RegExp(r'^[12][0-9]{3}$').hasMatch(date)) {
      probleme = 'Utilise quatre chiffres pour l’année.';
    } else if (widget.existants.any((v) => normaliser(v.titre) == normaliser(candidat.titre))) {
      probleme = 'Ce véhicule existe déjà. Tu peux préciser un surnom.';
    }
    if (probleme != null) {
      setState(() => erreur = probleme);
      return;
    }
    Navigator.pop(context, candidat);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Ajouter un véhicule'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Profil de simulation standard. Aucun capteur confirmé. Cette voiture sera conservée sur cet appareil.',
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('modele'),
          maxLength: 48,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Marque et modèle',
            hintText: 'Ex. Mazda MX-5',
          ),
          onChanged: (v) => modele = v,
        ),
        TextField(
          key: const ValueKey('annee'),
          maxLength: 4,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Année (facultatif)'),
          onChanged: (v) => annee = v,
        ),
        if (erreur != null)
          Text(erreur!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
      FilledButton(onPressed: enregistrer, child: const Text('Ajouter')),
    ],
  );
}

// Le filtre réduit uniquement les résultats, jamais la sélection d'un relevé.
class FiltreCategorie extends StatelessWidget {
  final Profil profil;
  final Categorie? valeur;
  final ValueChanged<Categorie?> modifier;
  const FiltreCategorie(this.profil, this.valeur, this.modifier, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(Icons.filter_list, size: 19, color: p.primary),
        const SizedBox(width: 10),
        Expanded(
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              isExpanded: true,
              value: valeur == null ? -1 : valeur!.index,
              icon: Icon(Icons.keyboard_arrow_down, color: p.onSurfaceVariant),
              style: TextStyle(
                fontFamily: "Roboto",
                color: p.primary,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
              items: [
                const DropdownMenuItem(value: -1, child: Text('Toutes les catégories')),
                for (final c in profil.categories)
                  DropdownMenuItem(
                    value: c.index,
                    child: Text(c.nom, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (i) {
                if (i != null) modifier(i < 0 ? null : Categorie.values[i]);
              },
            ),
          ),
        ),
        if (valeur != null)
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            tooltip: 'Effacer la catégorie',
            onPressed: () => modifier(null),
          ),
      ],
    );
  }
}
