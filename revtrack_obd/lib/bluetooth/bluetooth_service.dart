import 'package:flutter_classic_bluetooth/flutter_classic_bluetooth.dart';

class BluetoothService {

  final bluetooth = FlutterClassicBluetooth();

  Future<bool> estDisponible() async {
    return await bluetooth.isSupported();
  }

  Future<bool> estActive() async {
    return await bluetooth.isEnabled();
  }

  Future<bool> demanderAutorisation() async {

    final statut = await bluetooth.requestPermissions(
      permissions: {BtcPermission.connect},
    );

    return statut == BtcPermissionStatus.granted ||
           statut == BtcPermissionStatus.notRequired;
  }

    Future<List<BtcDevice>> appareilsAssocies() async {
    return await bluetooth.getPairedDevices();
  }

}