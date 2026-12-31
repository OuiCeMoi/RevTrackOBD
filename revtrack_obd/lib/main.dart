import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:path_provider/path_provider.dart';

import 'package:material_ui/material_ui.dart';

import 'affichage.dart';
import 'catalogue.dart';
import 'diagnostic.dart';
import 'mesures.dart';
import 'releves.dart';
import 'retours.dart';
import 'theme.dart';
import 'sons.dart';
import 'bluetooth/bluetooth_service.dart';

part 'demarrage.dart';
part 'stockage.dart';

void main() => runApp(Demarrage(Stockage()));

class RevTrack extends StatefulWidget {
  final EtatLocal? initial;
  final Stockage? stockage;
  const RevTrack({super.key, this.initial, this.stockage});
  @override
  State<RevTrack> createState() => _RevTrackState();
}

class _RevTrackState extends State<RevTrack> {
  late final etat = widget.initial ?? EtatLocal();
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'RevTrack OBD',
    debugShowCheckedModeBanner: false,
    theme: themeRevTrack(Brightness.light, accent: etat.accent),
    darkTheme: themeRevTrack(Brightness.dark, accent: etat.accent),
    themeMode: etat.mode,
    home: Tableau(
      etat: etat,
      stockage: widget.stockage,
      actualiser: () => setState(() {}),
    ),
  );
}

class Tableau extends StatefulWidget {
  final EtatLocal etat;
  final Stockage? stockage;
  final VoidCallback actualiser;
  const Tableau({
    super.key,
    required this.etat,
    required this.stockage,
    required this.actualiser,
  });

  @override
  State<Tableau> createState() => _TableauState();
}

class Garage {
  final Profil profil;
  Garage(this.profil);
  late final perso = PagesPerso(profil);
  late final pages = Disposition.initiales(profil);
  late final moteur = MoteurDemo(profil.titre);
  late final carnet = Releves(profil);
  Vue vue = Vue.route;
}

class _TableauState extends State<Tableau> {
  // La destination du bas et la vue du tableau sont indépendantes.
  int onglet = 0;
  EtatLocal get etat => widget.etat;
  Map<Profil, Garage> get garage => etat.garage;
  Profil get profil => etat.profil;
  Future<bool> sauvegarder() async {
    final ok = await widget.stockage?.sauver(etat) ?? true;
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Sauvegarde impossible sur cet appareil.'),
            action: SnackBarAction(label: 'Réessayer', onPressed: sauvegarder),
          ),
        );
    }
    return ok;
  }

  void preferences(VoidCallback modifier) {
    modifier();
    widget.actualiser();
    sauvegarder();
  }

  Garage get actif => garage[profil]!;
  final tele = Telemetrie();
  MoteurDemo get moteur => actif.moteur;
  Releves get carnet => actif.carnet;
  final brouillon = Brouillon();
  bool lie = false;
  late final Timer timer;

  final serviceBluetooth = BluetoothService();
  bool verificationEnCours = false;

  @override
  void initState() {
    super.initState();
    tele.profil = profil;
    tele.changerSource(etat.simulation);
    timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!tele.simulation) return;
      tele.actualiser();
      carnet.cours?.ajouter(tele.valeurs);
      if (onglet < 2 && ModalRoute.of(context)?.isCurrent == true) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  void stationner(bool oui) {
    moteur.invalider();
    tele.arret = oui;
    tele.actualiser();
  }

  Future<void> ouvrirDiagnostic() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => Diagnostic(
          moteur: moteur,
          sauvegarder: sauvegarder,
          simulation: tele.simulation,
          enregistrement: carnet.cours != null,
          estArrete: () =>
              tele.arret &&
              tele.valeurs[Mesure.vitesse] == 0 &&
              tele.valeurs[Mesure.regime] == 0,
          stationner: stationner,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<String> verifierBoitier() async {
    if (!await serviceBluetooth.estDisponible()) {
      return 'Bluetooth non disponible sur cet appareil.';
    }
    if (!await serviceBluetooth.demanderAutorisation()) {
      return 'Autorisation Bluetooth refusée.';
    }
    if (!await serviceBluetooth.estActive()) {
      return 'Active le Bluetooth de ton téléphone.';
    }
    final appareils = await serviceBluetooth.appareilsAssocies();
    final vgateTrouve = appareils.any(
      (appareil) => appareil.name?.trim().toLowerCase() == 'android-vlink',
    );
    if (vgateTrouve) {
      return 'Vgate iCar Pro trouvé parmi les appareils associés !';
    }
    return 'Boîtier Android-Vlink introuvable.';
  }

  Future<void> connecter() async {
    if (verificationEnCours) return;

    String message;

    if (tele.simulation) {
      setState(() {
        lie = !lie;
        moteur.invalider();
      });

      message = lie
          ? 'Vgate · connexion simulée uniquement.'
          : 'Liaison simulée coupée.';
    } else {
      verificationEnCours = true;

      try {
        message = await verifierBoitier();
      } catch (erreur) {
        message = 'Erreur Bluetooth : $erreur';
      } finally {
        verificationEnCours = false;
      }
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 4)),
      );
  }

  Widget entete(ColorScheme p, bool compact) {
    final orange = p.brightness == Brightness.dark
        ? const Color(0xFFFFB665)
        : const Color(0xFFAB5500);
    final voyant = tele.simulation && moteur.voyant;
    Widget action(
      String nom,
      IconData icone,
      Color couleur,
      VoidCallback? clic,
    ) => MediaQuery.sizeOf(context).width < 320
        ? IconButton(
            tooltip: nom,
            icon: Icon(icone, color: couleur, size: 18),
            onPressed: clic,
            style: IconButton.styleFrom(
              minimumSize: const Size(40, 40),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          )
        : TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: couleur,
              backgroundColor: Color.alphaBlend(
                couleur.withAlpha(25),
                p.surface,
              ),
              padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              minimumSize: const Size(44, 44),
              textStyle: TextStyle(
                fontFamily: 'Roboto',
                fontWeight: FontWeight.w600,
                fontSize: compact ? 11 : 12,
              ),
            ),
            onPressed: clic,
            icon: Icon(icone, size: 16),
            label: Text(nom),
          );
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: () => setState(() => onglet = 2),
            child: SizedBox(
              height: 48,
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    children: [
                      if (!compact || !voyant) ...[
                        Transform(
                          transform: Matrix4.skewX(-0.3),
                          alignment: Alignment.center,
                          child: Row(
                            children: [
                              for (final alpha in [85, 170, 255])
                                Container(
                                  width: 5,
                                  height: 22,
                                  margin: const EdgeInsets.only(right: 2),
                                  color: p.primary.withAlpha(alpha),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            profil.nom,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            [
                              if (profil.annee.isNotEmpty) profil.annee,
                              tele.simulation ? 'Simulation' : 'Hors ligne',
                            ].join(' · '),
                            style: TextStyle(
                              color: p.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        action(
          lie ? 'Lié · démo' : 'Connecter',
          Icons.bluetooth,
          p.primary,
          carnet.cours == null ? connecter : null,
        ),
        if (voyant) ...[
          const SizedBox(width: 5),
          action(
            'Moteur',
            Icons.warning_amber_rounded,
            orange,
            ouvrirDiagnostic,
          ),
        ],
      ],
    );
  }

  Future<void> choisirProfil() async {
    if (carnet.cours != null) return;
    final choix = await showModalBottomSheet<Profil>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Choisir un véhicule',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              for (final v in garage.keys)
                ListTile(
                  leading: const Icon(Icons.directions_car_outlined),
                  title: Text(v.nom),
                  subtitle: Text(
                    '${v.detail} · ${v.mesures.length} mesures simulées',
                  ),
                  selected: v == profil,
                  trailing: v == profil ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(context, v),
                ),
              ListTile(
                leading: const Icon(Icons.add_circle_outline),
                title: const Text('Ajouter un véhicule'),
                subtitle: const Text(
                  'Profil de simulation enregistré sur cet appareil',
                ),
                onTap: () async {
                  final nouveau = await showDialog<Profil>(
                    context: context,
                    builder: (_) => NouveauVehicule(garage.keys),
                  );
                  if (context.mounted && nouveau != null){
                    Navigator.pop(context, nouveau);
                  }
                },
              ),
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Profils de démonstration. Chaque véhicule conserve ses réglages, ses relevés et ses diagnostics sur cet appareil.',
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choix == null || choix == profil || carnet.cours != null){
      return;
    }
    setState(() {
      moteur.invalider();
      garage.putIfAbsent(choix, () => Garage(choix));
      etat.profil = choix;
      tele.profil = choix;
      moteur.invalider();
      lie = false;
      brouillon.joint = null;
      tele.changerSource(tele.simulation);
    });
    await sauvegarder();
  }

  Widget vehicule() => ListView(
    children: [
      Text('Véhicule', style: Theme.of(context).textTheme.titleLarge),
      Card(
        child: ListTile(
          leading: const Icon(Icons.directions_car_outlined),
          title: Text(profil.nom),
          subtitle: Text(profil.detail),
          trailing: const Icon(Icons.swap_horiz),
          onTap: carnet.cours == null ? choisirProfil : null,
        ),
      ),
      TextButton.icon(
        icon: const Icon(Icons.swap_horiz),
        label: Text(
          carnet.cours == null
              ? 'Changer de véhicule'
              : 'Arrête le relevé pour changer de véhicule',
        ),
        onPressed: carnet.cours == null ? choisirProfil : null,
      ),
      ListTile(
        leading: const Icon(Icons.memory),
        title: const Text('Calculateur'),
        subtitle: Text(tele.simulation ? 'Simulé' : 'Hors ligne'),
      ),
      ListTile(
        leading: const Icon(Icons.bluetooth),
        title: const Text('Boîtier'),
        subtitle: Text(lie ? 'Vgate · liaison simulée' : 'Non connecté'),
      ),
      ListTile(
        leading: const Icon(Icons.warning_amber_rounded),
        title: const Text('Diagnostic moteur'),
        subtitle: Text(
          !tele.simulation
              ? 'État inconnu'
              : moteur.voyant
              ? 'Voyant moteur allumé'
              : 'Voyant moteur éteint',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: ouvrirDiagnostic,
      ),
      ListTile(
        leading: const Icon(Icons.history),
        title: const Text('Rapports de diagnostic'),
        subtitle: Text('${moteur.rapports.length} en simulation'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => voirRapports(context, moteur),
      ),
      ExpansionTile(
        leading: const Icon(Icons.speed),
        title: const Text('Mesures disponibles'),
        subtitle: Text(
          tele.simulation
              ? '${profil.mesures.length} mesures simulées'
              : 'Hors ligne · aucune mesure confirmée',
        ),
        children: [
          if (tele.simulation)
            ListeProfil(profil, key: ObjectKey(profil))
          else
            const ListTile(
              title: Text('Aucune lecture du calculateur disponible.'),
            ),
        ],
      ),
    ],
  );

  Widget reglages() => ListView(
    children: [
      Text('Réglages', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 16),
      const Text('Thème'),
      Wrap(
        spacing: 6,
        children: [
          for (final option in ThemeMode.values)
            ChoiceChip(
              label: Text(const ['Système', 'Clair', 'Sombre'][option.index]),
              selected: etat.mode == option,
              onSelected: (_) => preferences(() => etat.mode = option),
            ),
        ],
      ),
      const SizedBox(height: 12),
      const Text('Couleur principale'),
      Wrap(
        spacing: 6,
        children: [
          for (var i = 0; i < 3; i++)
            ChoiceChip(
              label: Text(const ['Bleu', 'Menthe', 'Violet'][i]),
              selected: etat.accent == i,
              onSelected: (_) => preferences(() => etat.accent = i),
            ),
        ],
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Simulation des données'),
        subtitle: Text(
          carnet.cours != null ? 'Arrête le relevé pour changer de source.' : 'Génère des données fictives pour tester les affichages sans véhicule.',
        ),
        value: tele.simulation,
        onChanged: carnet.cours != null
            ? null
            : (v) => setState(() {
                moteur.invalider();
                lie = false;
                etat.simulation = v;
                tele.changerSource(v);
                sauvegarder();
              }),
      ),
      const Divider(),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.history),
        title: const Text('Historique des mises à jour'),
        subtitle: const Text('RevTrack OBD · $versionAtelier'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const Journal()),
        ),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.chat_bubble_outline),
        title: const Text('Faire un retour'),
        subtitle: Text(
          brouillon.message.trim().isEmpty
              ? 'Suggestion, bug ou avis'
              : 'Reprendre le brouillon',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => Retour(brouillon, profil)),
          );
          if (mounted) setState(() {});
        },
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 370;
    final corps = switch (onglet) {
      0 => Affichage(
        donnees: tele,
        profil: profil,
        pages: actif.pages,
        perso: actif.perso,
        vue: actif.vue,
        choisir: (v) {
          setState(() => actif.vue = v);
          sauvegarder();
        },
        sauvegarder: sauvegarder,
      ),
      1 => PageReleves(carnet, tele, sauvegarder: sauvegarder),
      2 => vehicule(),
      _ => reglages(),
    };
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            compact ? 10 : 16,
            5,
            compact ? 10 : 16,
            4,
          ),
          child: Column(
            children: [
              entete(p, compact),
              if (tele.arret && onglet == 0)
                TextButton(
                  onPressed: carnet.cours == null
                      ? () => setState(() => stationner(false))
                      : null,
                  child: const Text(
                    'Moteur coupé · Reprendre la route simulée',
                  ),
                ),
              const SizedBox(height: 5),
              Expanded(child: corps),
            ],
          ),
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: p.outlineVariant)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              for (int i = 0; i < 4; i++)
                Expanded(
                  child: Semantics(
                    selected: onglet == i,
                    child: InkWell(
                      onTap: () => setState(() => onglet = i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              const [
                                Icons.speed,
                                Icons.show_chart,
                                Icons.directions_car_outlined,
                                Icons.tune,
                              ][i],
                              size: 20,
                              color: onglet == i
                                  ? p.primary
                                  : p.onSurfaceVariant,
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                const [
                                  'Affichage',
                                  'Relevés',
                                  'Véhicule',
                                  'Réglages',
                                ][i],
                                style: TextStyle(
                                  color: onglet == i
                                      ? p.primary
                                      : p.onSurfaceVariant,
                                  fontWeight: onglet == i
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
