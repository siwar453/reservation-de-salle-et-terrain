import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:table_calendar/table_calendar.dart';

class ReservationPage extends StatefulWidget {
  final String nomSalle;

  const ReservationPage({
    super.key,
    required this.nomSalle,
  });

  @override
  State<ReservationPage> createState() => _ReservationPageState();
}

class _ReservationPageState extends State<ReservationPage> {
  final nomController = TextEditingController();

  DateTime? dateReservation;
  TimeOfDay? heureDebut;
  TimeOfDay? heureFin;

  bool chargement = false;

  Future<void> choisirDate() async {
    final date = await showDialog<DateTime>(
      context: context,
      builder: (context) {
        DateTime selectedDate =
            dateReservation ?? DateTime.now();

        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Choisir une date'),
              content: SizedBox(
                width: 350,
                child: TableCalendar(
                  firstDay: DateTime.now(),
                  lastDay: DateTime.now().add(
                    const Duration(days: 365),
                  ),
                  focusedDay: selectedDate,
                  selectedDayPredicate: (day) =>
                      isSameDay(selectedDate, day),
                  onDaySelected: (selected, focused) {
                    setDialogState(() {
                      selectedDate = selected;
                    });
                  },
                  calendarStyle: const CalendarStyle(
                    selectedDecoration: BoxDecoration(
                      color: Color(0xFF2457C5),
                      shape: BoxShape.circle,
                    ),
                    todayDecoration: BoxDecoration(
                      color: Colors.blueGrey,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Annuler'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(
                    context,
                    selectedDate,
                  ),
                  child: const Text('Confirmer'),
                ),
              ],
            );
          },
        );
      },
    );

    if (!mounted) return;

    if (date != null) {
      setState(() {
        dateReservation = date;
      });
    }
  }

  Future<void> choisirHeureDebut() async {
    final heure = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
    );

    if (!mounted) return;

    if (heure != null) {
      setState(() {
        heureDebut = heure;
      });
    }
  }

  Future<void> choisirHeureFin() async {
    final heure = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
    );

    if (!mounted) return;

    if (heure != null) {
      setState(() {
        heureFin = heure;
      });
    }
  }

  // Calculer les heures déjà réservées pendant la semaine
  Future<int> calculerMinutesReserveesSemaine(
      String uid,
      DateTime date,
      ) async {
    // Début de semaine : lundi
    final debutSemaine = DateTime(
      date.year,
      date.month,
      date.day,
    ).subtract(Duration(days: date.weekday - 1));

    final finSemaine = debutSemaine.add(
      const Duration(days: 7),
    );

    final snapshot = await FirebaseFirestore.instance
        .collection('reservations')
        .where('userId', isEqualTo: uid)
        .get();

    int totalMinutes = 0;

    for (final doc in snapshot.docs) {
      final data = doc.data();

      final statut = data['statut'];

      // Compter les réservations en attente et confirmées
      if (statut != 'En attente' &&
          statut != 'Confirmée') {
        continue;
      }

      final valeurDate = data['dateReservation'];

      if (valeurDate is! Timestamp) continue;

      final dateExistante = valeurDate.toDate();

      if (dateExistante.isBefore(debutSemaine) ||
          !dateExistante.isBefore(finSemaine)) {
        continue;
      }

      final debut = data['debutMinutes'];
      final fin = data['finMinutes'];

      if (debut is num && fin is num) {
        totalMinutes += fin.toInt() - debut.toInt();
      }
    }

    return totalMinutes;
  }

  Future<void> confirmerReservation() async {
    if (nomController.text.trim().isEmpty ||
        dateReservation == null ||
        heureDebut == null ||
        heureFin == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez remplir tous les champs'),
        ),
      );
      return;
    }

    final debut = heureDebut!.hour * 60 + heureDebut!.minute;
    final fin = heureFin!.hour * 60 + heureFin!.minute;

    if (fin <= debut) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'L’heure de fin doit être après l’heure de début',
          ),
        ),
      );
      return;
    }

    final utilisateur = FirebaseAuth.instance.currentUser;

    if (utilisateur == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez vous connecter'),
        ),
      );
      return;
    }

    setState(() {
      chargement = true;
    });

    try {
      final firestore = FirebaseFirestore.instance;

      // Vérifier la limite de 4 heures par semaine
      final minutesDejaReservees =
      await calculerMinutesReserveesSemaine(
        utilisateur.uid,
        dateReservation!,
      );

      if (!mounted) return;

      final minutesNouvelleReservation = fin - debut;

      if (minutesDejaReservees +
          minutesNouvelleReservation >
          240) {
        final minutesRestantes =
            240 - minutesDejaReservees;

        final message = minutesRestantes <= 0
            ? 'Vous avez atteint la limite de 4 heures par semaine.'
            : 'Limite de 4 heures par semaine dépassée. '
            'Il vous reste $minutesRestantes minutes.';

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );

        return;
      }

      final reservationRef =
      firestore.collection('reservations').doc();

      final availabilityRef = firestore
          .collection('reservation_availability')
          .doc(reservationRef.id);

      final batch = firestore.batch();

      batch.set(reservationRef, {
        'userId': utilisateur.uid,
        'nomEtudiant': nomController.text.trim(),
        'nomSalle': widget.nomSalle,
        'dateReservation': Timestamp.fromDate(dateReservation!),
        'heureDebut': heureDebut!.format(context),
        'heureFin': heureFin!.format(context),
        'debutMinutes': debut,
        'finMinutes': fin,
        'statut': 'En attente',
        'createdAt': FieldValue.serverTimestamp(),
      });

      batch.set(availabilityRef, {
        'ownerUid': utilisateur.uid,
        'nomSalle': widget.nomSalle,
        'dateReservation': Timestamp.fromDate(dateReservation!),
        'debutMinutes': debut,
        'finMinutes': fin,
        'statut': 'En attente',
      });

      await batch.commit();

      if (!mounted) return;

      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Réservation enregistrée'),
          content: const Text(
            'Votre réservation a été enregistrée avec succès !',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Terminer'),
            ),
          ],
        ),
      );

      if (!mounted) return;

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de l’enregistrement : $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          chargement = false;
        });
      }
    }
  }

  @override
  void dispose() {
    nomController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FC),
      appBar: AppBar(
        title: const Text('Réservation'),
        backgroundColor: const Color(0xFF2457C5),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              Icons.event_available,
              size: 75,
              color: Color(0xFF2457C5),
            ),
            const SizedBox(height: 15),
            const Text(
              'Formulaire de réservation',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
                color: Color(0xFF183B80),
              ),
            ),
            const SizedBox(height: 25),
            Text(
              'Salle : ${widget.nomSalle}',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: nomController,
              decoration: InputDecoration(
                labelText: 'Nom de l’étudiant',
                prefixIcon: const Icon(Icons.person),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Card(
              color: Colors.white,
              child: ListTile(
                leading: const Icon(
                  Icons.calendar_month,
                  color: Color(0xFF2457C5),
                ),
                title: const Text('Date de réservation'),
                subtitle: Text(
                  dateReservation == null
                      ? 'Choisir une date'
                      : '${dateReservation!.day}/${dateReservation!.month}/${dateReservation!.year}',
                ),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: choisirDate,
              ),
            ),
            const SizedBox(height: 12),
            Card(
              color: Colors.white,
              child: ListTile(
                leading: const Icon(
                  Icons.access_time,
                  color: Color(0xFF2457C5),
                ),
                title: const Text('Heure de début'),
                subtitle: Text(
                  heureDebut == null
                      ? 'Choisir l’heure'
                      : heureDebut!.format(context),
                ),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: choisirHeureDebut,
              ),
            ),
            const SizedBox(height: 12),
            Card(
              color: Colors.white,
              child: ListTile(
                leading: const Icon(
                  Icons.access_time_filled,
                  color: Color(0xFF2457C5),
                ),
                title: const Text('Heure de fin'),
                subtitle: Text(
                  heureFin == null
                      ? 'Choisir l’heure'
                      : heureFin!.format(context),
                ),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: choisirHeureFin,
              ),
            ),
            const SizedBox(height: 30),
            SizedBox(
              height: 55,
              child: ElevatedButton(
                onPressed:
                chargement ? null : confirmerReservation,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2457C5),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: chargement
                    ? const CircularProgressIndicator(
                  color: Colors.white,
                )
                    : const Text(
                  'Confirmer la réservation',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}