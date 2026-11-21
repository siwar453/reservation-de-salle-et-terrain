import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'reservation_page.dart';

class DetailsSallePage extends StatefulWidget {
  final String nom;
  final String type;
  final String capacite;

  const DetailsSallePage({
    super.key,
    required this.nom,
    required this.type,
    required this.capacite,
  });

  @override
  State<DetailsSallePage> createState() => _DetailsSallePageState();
}

class _DetailsSallePageState extends State<DetailsSallePage> {
  DateTime dateSelectionnee = DateUtils.dateOnly(DateTime.now());

  String afficherDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  int? convertirMinutes(dynamic valeur) {
    if (valeur is num) return valeur.toInt();

    if (valeur is String) {
      final texte = valeur.trim();
      final match = RegExp(
        r'^(\d{1,2}):(\d{2})(?:\s*(AM|PM))?$',
        caseSensitive: false,
      ).firstMatch(texte);

      if (match == null) return null;

      int heure = int.parse(match.group(1)!);
      final minute = int.parse(match.group(2)!);
      final periode = match.group(3)?.toUpperCase();

      if (periode == 'PM' && heure < 12) heure += 12;
      if (periode == 'AM' && heure == 12) heure = 0;

      return heure * 60 + minute;
    }

    return null;
  }

  String afficherHeure(int? minutes) {
    if (minutes == null) return '--:--';

    final heure = minutes ~/ 60;
    final minute = minutes % 60;

    return '${heure.toString().padLeft(2, '0')}:'
        '${minute.toString().padLeft(2, '0')}';
  }

  Future<void> choisirDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: dateSelectionnee,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );

    if (date != null) {
      setState(() {
        dateSelectionnee = DateUtils.dateOnly(date);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FC),
      appBar: AppBar(
        title: const Text('Détails de la salle'),
        backgroundColor: const Color(0xFF2457C5),
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 15),

            const Icon(
              Icons.meeting_room_rounded,
              size: 85,
              color: Color(0xFF2457C5),
            ),

            const SizedBox(height: 15),

            Text(
              widget.nom,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
                color: Color(0xFF183B80),
              ),
            ),

            const SizedBox(height: 20),

            Card(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Type : ${widget.type}',
                      style: const TextStyle(fontSize: 17),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Capacité : ${widget.capacite}',
                      style: const TextStyle(fontSize: 17),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 15),

            const Text(
              'Disponibilité',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: Color(0xFF183B80),
              ),
            ),

            const SizedBox(height: 10),

            OutlinedButton.icon(
              onPressed: choisirDate,
              icon: const Icon(Icons.calendar_month),
              label: Text('Date : ${afficherDate(dateSelectionnee)}'),
            ),

            const SizedBox(height: 10),

            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('reservation_availability')
                    .where('nomSalle', isEqualTo: widget.nom)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        'Erreur : ${snapshot.error}',
                        style: const TextStyle(color: Colors.red),
                      ),
                    );
                  }

                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(),
                    );
                  }

                  final reservations = snapshot.data!.docs.where((doc) {
                    final data = doc.data();
                    final date = data['dateReservation'];
                    final statut = data['statut'];

                    if (date is! Timestamp) return false;

                    final memeDate = DateUtils.isSameDay(
                      date.toDate(),
                      dateSelectionnee,
                    );

                    final statutBloquant =
                        statut == 'En attente' || statut == 'Confirmée';

                    return memeDate && statutBloquant;
                  }).toList();

                  reservations.sort((a, b) {
                    final debutA = convertirMinutes(
                      a.data()['debutMinutes'],
                    ) ?? 0;

                    final debutB = convertirMinutes(
                      b.data()['debutMinutes'],
                    ) ?? 0;

                    return debutA.compareTo(debutB);
                  });

                  if (reservations.isEmpty) {
                    return const Card(
                      color: Colors.white,
                      child: Padding(
                        padding: EdgeInsets.all(18),
                        child: Row(
                          children: [
                            Icon(Icons.check_circle, color: Colors.green),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Disponible : aucun réservation pour cette date.',
                                style: TextStyle(fontSize: 15),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return ListView(
                    children: [
                      const Text(
                        'Horaires déjà réservés :',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),

                      ...reservations.map((doc) {
                        final data = doc.data();

                        final debut = convertirMinutes(
                          data['debutMinutes'] ?? data['heureDebut'],
                        );

                        final fin = convertirMinutes(
                          data['finMinutes'] ?? data['heureFin'],
                        );

                        return Card(
                          color: Colors.white,
                          child: ListTile(
                            leading: const Icon(
                              Icons.access_time,
                              color: Color(0xFF2457C5),
                            ),
                            title: Text(
                              '${afficherHeure(debut)} - ${afficherHeure(fin)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text('Statut : ${data['statut']}'),
                          ),
                        );
                      }),
                    ],
                  );
                },
              ),
            ),

            const SizedBox(height: 12),

            SizedBox(
              height: 55,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ReservationPage(
                        nomSalle: widget.nom,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.calendar_month),
                label: const Text(
                  'Réserver cette salle',
                  style: TextStyle(fontSize: 17),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2457C5),
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}