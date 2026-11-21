import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:qr_flutter/qr_flutter.dart';

class MesReservationsPage extends StatelessWidget {
  const MesReservationsPage({super.key});

  // Vérifier si la réservation peut être annulée
  bool peutAnnuler(Map<String, dynamic> data) {
    final statut = data['statut'];
    final date = data['dateReservation'];
    final debut = data['debutMinutes'];

    if (statut != 'En attente' && statut != 'Confirmée') {
      return false;
    }

    if (date is! Timestamp || debut is! num) {
      return false;
    }

    final dateReservation = date.toDate();

    final debutReservation = DateTime(
      dateReservation.year,
      dateReservation.month,
      dateReservation.day,
    ).add(Duration(minutes: debut.toInt()));

    final limiteAnnulation = debutReservation.subtract(
      const Duration(hours: 1),
    );

    return DateTime.now().isBefore(limiteAnnulation);
  }

  Future<void> annulerReservation(
      BuildContext context,
      String reservationId,
      Map<String, dynamic> data,
      ) async {
    final statut = data['statut'];
    final date = data['dateReservation'];
    final debut = data['debutMinutes'];

    if (statut != 'En attente' && statut != 'Confirmée') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cette réservation ne peut pas être annulée.'),
        ),
      );
      return;
    }

    if (date is! Timestamp || debut is! num) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Informations de réservation invalides.'),
        ),
      );
      return;
    }

    final dateReservation = date.toDate();

    final debutReservation = DateTime(
      dateReservation.year,
      dateReservation.month,
      dateReservation.day,
    ).add(Duration(minutes: debut.toInt()));

    final limiteAnnulation = debutReservation.subtract(
      const Duration(hours: 1),
    );

    if (!DateTime.now().isBefore(limiteAnnulation)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Annulation impossible : il faut annuler au moins 1 heure avant le début.',
          ),
        ),
      );
      return;
    }

    final confirmation = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Annuler la réservation'),
        content: const Text(
          'Voulez-vous vraiment annuler cette réservation ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Non'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Oui, annuler'),
          ),
        ],
      ),
    );

    if (confirmation != true || !context.mounted) return;

    // Vérifier encore une fois la limite après confirmation
    if (!DateTime.now().isBefore(limiteAnnulation)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Le délai autorisé pour annuler est dépassé.',
          ),
        ),
      );
      return;
    }

    try {
      final firestore = FirebaseFirestore.instance;

      final reservationRef = firestore
          .collection('reservations')
          .doc(reservationId);

      final availabilityRef = firestore
          .collection('reservation_availability')
          .doc(reservationId);

      // Modifier les deux documents ensemble
      final batch = firestore.batch();

      batch.update(reservationRef, {
        'statut': 'Annulée',
      });

      batch.update(availabilityRef, {
        'statut': 'Annulée',
      });

      await batch.commit();

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Réservation annulée avec succès.'),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur : $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final utilisateur = FirebaseAuth.instance.currentUser;

    if (utilisateur == null) {
      return const Scaffold(
        body: Center(
          child: Text('Veuillez vous connecter.'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes réservations'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('reservations')
            .where('userId', isEqualTo: utilisateur.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Erreur : ${snapshot.error}',
                textAlign: TextAlign.center,
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final reservations = snapshot.data?.docs ?? [];

          if (reservations.isEmpty) {
            return const Center(
              child: Text('Aucune réservation pour le moment.'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: reservations.length,
            itemBuilder: (context, index) {
              final doc = reservations[index];
              final data = doc.data();

              final date = data['dateReservation'] as Timestamp?;
              final statut = data['statut'] ?? 'En attente';

              final annulationPossible = peutAnnuler(data);

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.event_available),
                  ),
                  title: Text(
                    data['nomSalle'] ?? 'Salle inconnue',
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Date : ${date != null ? date.toDate().toString().split(' ')[0] : 'Non définie'}',
                      ),
                      Text('Début : ${data['heureDebut'] ?? '--'}'),
                      Text('Fin : ${data['heureFin'] ?? '--'}'),
                      Text('Statut : $statut'),

                      if (statut == 'Confirmée') ...[
                        const SizedBox(height: 12),
                        const Text(
                          'QR Code de votre réservation',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: QrImageView(
                            data: doc.id,
                            version: QrVersions.auto,
                            size: 180,
                          ),
                        ),
                      ],
                    ],
                  ),
                  trailing: statut == 'Annulée'
                      ? const Icon(
                    Icons.cancel,
                    color: Colors.red,
                  )
                      : annulationPossible
                      ? IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      color: Colors.red,
                    ),
                    tooltip: 'Annuler la réservation',
                    onPressed: () {
                      annulerReservation(
                        context,
                        doc.id,
                        data,
                      );
                    },
                  )
                      : const Icon(
                    Icons.lock_clock,
                    color: Colors.grey,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}