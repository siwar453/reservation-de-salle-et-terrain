import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';

class ScannerReservationPage extends StatefulWidget {
  const ScannerReservationPage({super.key});

  @override
  State<ScannerReservationPage> createState() =>
      _ScannerReservationPageState();
}

class _ScannerReservationPageState
    extends State<ScannerReservationPage> {
  bool traitementEnCours = false;

  final MobileScannerController controller =
  MobileScannerController();

  // Vérifier la réservation dans Firebase
  Future<void> verifierReservation(String id) async {
    if (traitementEnCours) return;

    traitementEnCours = true;

    try {
      final ref = FirebaseFirestore.instance
          .collection('reservations')
          .doc(id);

      final doc = await ref.get();

      if (!doc.exists) {
        throw Exception('Réservation introuvable.');
      }

      final data = doc.data()!;

      if (data['statut'] != 'Confirmée') {
        throw Exception('Cette réservation n’est pas confirmée.');
      }

      if (data['presenceConfirmee'] == true) {
        throw Exception('Présence déjà confirmée.');
      }

      final date = (data['dateReservation'] as Timestamp).toDate();
      final horaire = (data['heureDebut'] as String).split(':');

      final debut = DateTime(
        date.year,
        date.month,
        date.day,
        int.parse(horaire[0]),
        int.parse(horaire[1]),
      );

      final maintenant = DateTime.now();

      if (maintenant.isBefore(debut) ||
          maintenant.isAfter(
            debut.add(const Duration(minutes: 15)),
          )) {
        throw Exception(
          'Le délai de confirmation de présence est dépassé ou pas encore commencé.',
        );
      }

      await ref.update({
        'presenceConfirmee': true,
        'presenceAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Présence confirmée avec succès !'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur : $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      traitementEnCours = false;
    }
  }

  // Choisir une image QR Code depuis la galerie
  Future<void> choisirImageQR() async {
    try {
      final picker = ImagePicker();

      final image = await picker.pickImage(
        source: ImageSource.gallery,
      );

      if (image == null) return;

      await controller.stop();

      final capture = await controller.analyzeImage(image.path);

      if (!mounted) return;

      if (capture == null || capture.barcodes.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Aucun QR Code trouvé dans cette image.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final id = capture.barcodes.first.rawValue;

      if (id == null || id.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('QR Code invalide.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      await verifierReservation(id);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur de lecture de l’image : $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        await controller.start();
      }
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scanner QR Code'),
        backgroundColor: const Color(0xFF2457C5),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: choisirImageQR,
            icon: const Icon(Icons.image),
            tooltip: 'Choisir une image',
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: controller,
            onDetect: (capture) {
              final codes = capture.barcodes;

              if (codes.isEmpty) return;

              final id = codes.first.rawValue;

              if (id != null && id.isNotEmpty) {
                verifierReservation(id);
              }
            },
          ),
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                border: Border.all(
                  color: Colors.green,
                  width: 4,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
          const Positioned(
            bottom: 40,
            left: 20,
            right: 20,
            child: Text(
              'Scannez le QR Code avec la caméra ou choisissez une image depuis la galerie.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}