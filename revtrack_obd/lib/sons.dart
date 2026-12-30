import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

enum Son {
  indicateur('Indicateur', 880, 190, .055, 12, 12),
  alerte('Alerte', 1320, 240, .055, 12, 47),
  alarme('Alarme', 1500, 350, .14, 4, 344);

  const Son(this.nom, this.hz, this.ms, this.amplitude, this.attaque, this.maintien);
  final String nom;
  final int hz, ms, attaque, maintien;
  final double amplitude;

  // PCM mono, 16 bits. Une courte rampe évite les claquements.
  Uint8List onde() {
    const frequence = 48000;
    final n = frequence * ms ~/ 1000;
    final data = ByteData(44 + 2 * n);
    void mot(int i, String texte) {
      for (final (j, c) in texte.codeUnits.indexed) {
        data.setUint8(i + j, c);
      }
    }

    void court(int i, int v) => data.setInt16(i, v, Endian.little);
    void entier(int i, int v) => data.setInt32(i, v, Endian.little);
    mot(0, 'RIFF');
    entier(4, 36 + 2 * n);
    mot(8, 'WAVEfmt ');
    entier(16, 16);
    court(20, 1);
    court(22, 1);
    entier(24, frequence);
    entier(28, frequence * 2);
    court(32, 2);
    court(34, 16);
    mot(36, 'data');
    entier(40, n * 2);
    for (var i = 0; i < n; i++) {
      final t = i * 1000 / frequence;
      final gain = t < attaque
          ? t / attaque
          : t <= maintien
          ? 1.0
          : math.pow((ms - t) / (ms - maintien), sonTenu ? 1 : 3);
      court(
        44 + 2 * i,
        (32767 * amplitude * gain * math.sin(2 * math.pi * hz * i / frequence)).round(),
      );
    }
    return data.buffer.asUint8List();
  }

  bool get sonTenu => this == Son.alarme;
}

class LecteurBip {
  AudioPlayer? _lecteur;
  final _sons = <Son, Uint8List>{};
  Future<bool> _attente = Future.value(true);
  int _numero = 0;
  bool _ferme = false;

  Future<bool> jouer(Son son) {
    final id = ++_numero;
    return _attente = _attente.then((_) async {
      if (_ferme || id != _numero) return true;
      try {
        final lecteur = _lecteur ??= AudioPlayer();
        await lecteur.stop();
        if (!_ferme && id == _numero) {
          await lecteur.play(BytesSource(_sons.putIfAbsent(son, son.onde), mimeType: 'audio/wav'));
        }
        return true;
      } catch (_) {
        return false;
      }
    });
  }

  Future<void> fermer() async {
    _ferme = true;
    await _attente;
    try {
      await _lecteur?.dispose();
    } catch (_) {
      /* Plateforme indisponible. */
    }
  }
}
