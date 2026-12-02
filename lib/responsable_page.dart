import 'package:flutter/material.dart';
import 'ajouter_ressource_page.dart';
import 'gerer_ressources_page.dart';
import 'toutes_reservations_page.dart';
import 'scanner_reservation_page.dart';
import 'assistant_page.dart';

class ResponsablePage extends StatelessWidget {
  const ResponsablePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Espace Responsable'),
        backgroundColor: const Color(0xFF2457C5),
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Bienvenue Responsable !',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 25),

            // Ajouter une ressource
            Card(
              child: ListTile(
                leading: const Icon(Icons.add_business),
                title: const Text('Ajouter une ressource'),
                subtitle: const Text('Ajouter une salle ou un terrain'),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AjouterRessourcePage(),
                    ),
                  );
                },
              ),
            ),

            // Gérer les ressources
            Card(
              child: ListTile(
                leading: const Icon(Icons.meeting_room),
                title: const Text('Gérer les ressources'),
                subtitle: const Text('Consulter et modifier les ressources'),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const GererRessourcesPage(),
                    ),
                  );
                },
              ),
            ),

            // Toutes les réservations
            Card(
              child: ListTile(
                leading: const Icon(Icons.calendar_month),
                title: const Text('Toutes les réservations'),
                subtitle: const Text('Consulter toutes les réservations'),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                      const ToutesReservationsPage(),
                    ),
                  );
                },
              ),
            ),
// Assistant IA
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.smart_toy,
                  color: Color(0xFF2457C5),
                ),
                title: const Text('Assistant IA'),
                subtitle: const Text(
                  'Poser vos questions sur ReservaCampus',
                ),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AssistantPage(),
                    ),
                  );
                },
              ),
            ),
            // Scanner QR Code
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.qr_code_scanner,
                  color: Colors.green,
                ),
                title: const Text('Scanner QR Code'),
                subtitle: const Text(
                  'Confirmer la présence des étudiants',
                ),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                      const ScannerReservationPage(),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}