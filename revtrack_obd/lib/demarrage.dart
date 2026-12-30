part of 'main.dart';

class Demarrage extends StatefulWidget {
  final Stockage stockage;
  const Demarrage(this.stockage, {super.key});
  @override
  State<Demarrage> createState() => _DemarrageState();
}

class _DemarrageState extends State<Demarrage> {
  EtatLocal? etat;
  bool erreur = false;
  static const duree = Duration(milliseconds: 1500);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) charger();
    });
  }

  Future<void> charger() async {
    if (erreur) setState(() => erreur = false);
    final minimum = Future<void>.delayed(duree);
    EtatLocal? lu;
    try {
      lu = await widget.stockage.charger();
    } catch (e) {
      debugPrint('Lecture RevTrack impossible : $e');
    }
    await minimum;
    if (mounted) {
      setState(() {
        etat = lu;
        erreur = lu == null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (etat != null) return RevTrack(initial: etat, stockage: widget.stockage);
    return MaterialApp(
      title: 'RevTrack OBD',
      debugShowCheckedModeBanner: false,
      theme: themeRevTrack(Brightness.dark),
      home: Scaffold(
        body: erreur
            ? SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.folder_off_outlined, size: 38, color: bleuLumineux),
                        const SizedBox(height: 18),
                        const Text(
                          'Impossible de lire la sauvegarde',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Tes fichiers sont préservés. Vérifie le stockage de l’appareil et réessaie.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 22),
                        FilledButton(onPressed: charger, child: const Text('Réessayer')),
                      ],
                    ),
                  ),
                ),
              )
            : const EcranOuverture(),
      ),
    );
  }
}

class EcranOuverture extends StatelessWidget {
  const EcranOuverture({super.key});
  @override
  Widget build(BuildContext context) {
    final reduire = MediaQuery.disableAnimationsOf(context);
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -.12),
          radius: .79,
          colors: [Color(0xff111e35), Color(0xff0d1015)],
        ),
      ),
      child: Center(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Semantics(
                label: 'RevTrack OBD',
                excludeSemantics: true,
                child: TweenAnimationBuilder<double>(
                  duration: const Duration(milliseconds: 1320),
                  tween: Tween(begin: 0, end: 1),
                  builder: (_, valeur, _) {
                    final t = reduire ? 1.0 : valeur;
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.skewX(-.32),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final (i, bleus) in const [
                                [Color(0xff3256a3), Color(0xff1a3567)],
                                [Color(0xff568bff), Color(0xff204fc6)],
                                [Color(0xffa4d5ff), Color(0xff4982ff)],
                              ].indexed)
                                Transform.translate(
                                  offset: Offset(
                                    (1 -
                                            Curves.easeOutCubic.transform(
                                              ((t - i * .05) * 2.8).clamp(0, 1),
                                            )) *
                                        -10,
                                    0,
                                  ),
                                  child: Container(
                                    width: 17,
                                    height: 66,
                                    margin: const EdgeInsets.symmetric(horizontal: 3),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(2),
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: bleus,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: 'RevTrack'),
                              TextSpan(
                                text: ' OBD',
                                style: TextStyle(color: bleuLumineux, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                          style: TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.3,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 30),
                        SizedBox(
                          width: 126,
                          height: 3,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: ColoredBox(
                              color: const Color(0xff24304a),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  heightFactor: 1,
                                  widthFactor: Curves.easeInOutCubic.transform(t),
                                  child: const DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(colors: [bleuCobalt, bleuLumineux]),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
