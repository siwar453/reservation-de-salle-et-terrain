import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ToutesReservationsPage extends StatefulWidget {
  const ToutesReservationsPage({super.key});

  @override
  State<ToutesReservationsPage> createState() =>
      _ToutesReservationsPageState();
}

class _ToutesReservationsPageState
    extends State<ToutesReservationsPage> {
  bool verificationEnCours = false;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      libererReservationsExpirees();
    });
  }


  int? lireMinutes(dynamic valeur, dynamic heure) {
    if (valeur is num) return valeur.toInt();

    if (valeur is String) {
      final resultat = int.tryParse(valeur);
      if (resultat != null) return resultat;
    }

    if (heure is String && heure.contains(':')) {
      final morceaux = heure.split(':');

      if (morceaux.length == 2) {
        final h = int.tryParse(morceaux[0]);
        final m = int.tryParse(morceaux[1]);

        if (h != null && m != null &&
            h >= 0 && h <= 23 &&
            m >= 0 && m <= 59) {
          return h * 60 + m;
        }
      }
    }

    return null;
  }

  String dateKey(DateTime date) {
    return '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }


  Future<int> libererReservationsExpirees() async {
    final db = FirebaseFirestore.instance;
    int nombreTraite = 0;

    try {
      final snapshot = await db
          .collection('reservations')
          .where('statut', isEqualTo: 'Confirmée')
          .get();

      debugPrint(
        'Réservations confirmées : ${snapshot.docs.length}',
      );

      for (final document in snapshot.docs) {
        try {
          final reservationRef =
          db.collection('reservations').doc(document.id);

          final traite = await db.runTransaction<bool>(
                (transaction) async {
              final current =
              await transaction.get(reservationRef);

              if (!current.exists) return false;

              final data = current.data()!;

              if (data['statut'] != 'Confirmée') return false;
              if (data['presenceConfirmee'] == true) {
                return false;
              }

              final date = data['dateReservation'];
              final debut = lireMinutes(
                data['debutMinutes'],
                data['heureDebut'],
              );
              final salle = data['nomSalle'];

              if (date is! Timestamp ||
                  debut == null ||
                  salle is! String ||
                  salle.isEmpty) {
                debugPrint(
                  'Données invalides : ${document.id}',
                );
                return false;
              }

              final jour = date.toDate();

              final debutReservation = DateTime(
                jour.year,
                jour.month,
                jour.day,
              ).add(Duration(minutes: debut));

              final finDelai = debutReservation.add(
                const Duration(minutes: 15),
              );

              debugPrint('ID: ${document.id}');
              debugPrint('Début réservation: $debutReservation');
              debugPrint('Fin délai: $finDelai');
              debugPrint('Maintenant: ${DateTime.now()}');

              if (!DateTime.now().isAfter(finDelai)) {
                debugPrint('Délai non dépassé');
                return false;
              }

              final lockRef = db
                  .collection('reservation_locks')
                  .doc(
                Uri.encodeComponent(
                  '${salle}_${dateKey(jour)}',
                ),
              );

              final availabilityRef = db
                  .collection('reservation_availability')
                  .doc(document.id);

              // Lire les documents avant les écritures
              final lockSnapshot =
              await transaction.get(lockRef);

              final anciennes =
              lockSnapshot.data()?['reservations'];

              final restantes = <dynamic>[];

              if (anciennes is List) {
                for (final item in anciennes) {
                  if (item is Map &&
                      item['reservationId'] == document.id) {
                    continue;
                  }

                  restantes.add(item);
                }
              }

              transaction.update(reservationRef, {
                'statut': 'Non honorée',
              });

              transaction.set(
                availabilityRef,
                {'statut': 'Non honorée'},
                SetOptions(merge: true),
              );

              if (lockSnapshot.exists) {
                transaction.set(
                  lockRef,
                  {
                    'reservations': restantes,
                    'updatedAt': FieldValue.serverTimestamp(),
                  },
                  SetOptions(merge: true),
                );
              }

              return true;
            },
          );

          if (traite) {
            nombreTraite++;
            debugPrint(
              'Réservation expirée : ${document.id}',
            );
          }
        } catch (e) {
          debugPrint(
            'Erreur réservation ${document.id} : $e',
          );
        }
      }

      debugPrint('Total traité : $nombreTraite');
      return nombreTraite;
    } catch (e) {
      debugPrint('Erreur générale : $e');
      rethrow;
    }
  }

  // Bouton de vérification manuelle
  Future<void> verifierReservations() async {
    if (verificationEnCours) return;

    setState(() {
      verificationEnCours = true;
    });

    try {
      final nombre = await libererReservationsExpirees();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '$nombre réservation(s) passée(s) à Non honorée',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur : $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          verificationEnCours = false;
        });
      }
    }
  }

  // Accepter ou refuser une réservation
  Future<void> changerStatut(
      BuildContext context,
      String id,
      String nouveauStatut,
      ) async {
    final confirmation = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('$nouveauStatut la réservation ?'),
        content: Text(
          'Voulez-vous vraiment ${nouveauStatut.toLowerCase()} cette réservation ?',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(dialogContext, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );

    if (confirmation != true || !context.mounted) return;

    try {
      final db = FirebaseFirestore.instance;

      final reservationRef =
      db.collection('reservations').doc(id);

      if (nouveauStatut == 'Refusée') {
        final batch = db.batch();

        batch.update(reservationRef, {
          'statut': 'Refusée',
        });

        final availabilityRef =
        db.collection('reservation_availability').doc(id);

        batch.set(
          availabilityRef,
          {'statut': 'Refusée'},
          SetOptions(merge: true),
        );

        await batch.commit();
      } else {
        await db.runTransaction((transaction) async {
          final current =
          await transaction.get(reservationRef);

          if (!current.exists) {
            throw Exception('Réservation introuvable.');
          }

          final data = current.data()!;

          if (data['statut'] != 'En attente') {
            throw Exception(
              'Cette réservation a déjà été traitée.',
            );
          }

          final salle = data['nomSalle'] as String?;

          final date =
          (data['dateReservation'] as Timestamp?)?.toDate();

          if (salle == null || salle.isEmpty || date == null) {
            throw Exception(
              'Nom de salle ou date manquante.',
            );
          }

          final debut = lireMinutes(
            data['debutMinutes'],
            data['heureDebut'],
          );

          final fin = lireMinutes(
            data['finMinutes'],
            data['heureFin'],
          );

          if (debut == null || fin == null || fin <= debut) {
            throw Exception('Horaires de réservation invalides.');
          }

          final lockRef = db
              .collection('reservation_locks')
              .doc(
            Uri.encodeComponent(
              '${salle}_${dateKey(date)}',
            ),
          );

          final lockSnapshot =
          await transaction.get(lockRef);

          final lockData = lockSnapshot.data();

          final anciennesReservations =
          lockData?['reservations'];

          final reservationsDuJour =
          <Map<String, dynamic>>[];

          if (anciennesReservations is List) {
            for (final item in anciennesReservations) {
              if (item is! Map) continue;

              final autre = Map<String, dynamic>.from(item);

              if (autre['reservationId'] == id) continue;

              int? autreDebut = lireMinutes(
                autre['debutMinutes'],
                autre['heureDebut'],
              );

              int? autreFin = lireMinutes(
                autre['finMinutes'],
                autre['heureFin'],
              );

              if (autreDebut == null || autreFin == null) {
                final autreId = autre['reservationId'];

                if (autreId == null) continue;

                final autreRef = db
                    .collection('reservations')
                    .doc(autreId.toString());

                final autreDoc =
                await transaction.get(autreRef);

                if (!autreDoc.exists) continue;

                final autreData = autreDoc.data()!;

                autreDebut = lireMinutes(
                  autreData['debutMinutes'],
                  autreData['heureDebut'],
                );

                autreFin = lireMinutes(
                  autreData['finMinutes'],
                  autreData['heureFin'],
                );
              }

              if (autreDebut == null || autreFin == null) {
                throw Exception(
                  'Horaires d’une ancienne réservation invalides.',
                );
              }

              if (debut < autreFin && fin > autreDebut) {
                throw Exception(
                  'Cette salle est déjà réservée pendant cet horaire.',
                );
              }

              reservationsDuJour.add({
                'reservationId': autre['reservationId'],
                'debutMinutes': autreDebut,
                'finMinutes': autreFin,
              });
            }
          }

          reservationsDuJour.add({
            'reservationId': id,
            'debutMinutes': debut,
            'finMinutes': fin,
          });

          final availabilityRef =
          db.collection('reservation_availability').doc(id);

          // Écritures après toutes les lectures
          transaction.set(
            lockRef,
            {
              'reservations': reservationsDuJour,
              'updatedAt': FieldValue.serverTimestamp(),
            },
          );

          transaction.set(
            availabilityRef,
            {
              'ownerUid': data['userId'],
              'nomSalle': salle,
              'dateReservation': data['dateReservation'],
              'debutMinutes': debut,
              'finMinutes': fin,
              'statut': 'Confirmée',
            },
            SetOptions(merge: true),
          );

          transaction.update(reservationRef, {
            'statut': 'Confirmée',
            'debutMinutes': debut,
            'finMinutes': fin,
          });
        });
      }

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Réservation $nouveauStatut avec succès',
          ),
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
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FC),
      appBar: AppBar(
        title: const Text('Toutes les réservations'),
        backgroundColor: const Color(0xFF2457C5),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Vérifier les réservations expirées',
            onPressed: verificationEnCours
                ? null
                : verifierReservations,
            icon: verificationEnCours
                ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2,
              ),
            )
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('reservations')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Erreur : ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final reservations = snapshot.data!.docs;

          if (reservations.isEmpty) {
            return const Center(
              child: Text(
                'Aucune réservation pour le moment',
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(15),
            itemCount: reservations.length,
            itemBuilder: (context, index) {
              final document = reservations[index];

              final data =
              document.data() as Map<String, dynamic>;

              final date =
              (data['dateReservation'] as Timestamp?)
                  ?.toDate();

              final statut =
                  data['statut'] ?? 'En attente';

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFE5EDFF),
                          child: Icon(
                            Icons.event_note,
                            color: Color(0xFF2457C5),
                          ),
                        ),
                        title: Text(
                          data['nomEtudiant'] ??
                              'Étudiant inconnu',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Salle : ${data['nomSalle'] ?? '-'}',
                              ),
                              Text(
                                'Date : ${date == null ? '-' : '${date.day}/${date.month}/${date.year}'}',
                              ),
                              Text(
                                'Horaire : ${data['heureDebut'] ?? '-'} - ${data['heureFin'] ?? '-'}',
                              ),
                              Text('Statut : $statut'),
                            ],
                          ),
                        ),
                      ),
                      if (statut == 'En attente') ...[
                        const Divider(),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => changerStatut(
                                  context,
                                  document.id,
                                  'Confirmée',
                                ),
                                icon: const Icon(Icons.check),
                                label: const Text('Accepter'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => changerStatut(
                                  context,
                                  document.id,
                                  'Refusée',
                                ),
                                icon: const Icon(Icons.close),
                                label: const Text('Refuser'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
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