import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'details_salle.dart';

class SallesPage extends StatelessWidget {
  const SallesPage({super.key});

  IconData getIcon(String type) {
    switch (type.toLowerCase()) {
      case 'terrain':
        return Icons.sports_soccer;
      case 'laboratoire':
        return Icons.science;
      default:
        return Icons.meeting_room;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FC),
      appBar: AppBar(
        title: const Text('Nos espaces'),
        backgroundColor: const Color(0xFF2457C5),
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('ressources')
            .where('actif', isEqualTo: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Erreur de chargement des ressources'),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final ressources = snapshot.data?.docs ?? [];

          if (ressources.isEmpty) {
            return const Center(
              child: Text('Aucune ressource disponible'),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const Text(
                'Salles et terrains disponibles',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF183B80),
                ),
              ),
              const SizedBox(height: 20),

              for (final categorie in [
                'Salle',
                'Terrain',
                'Laboratoire'
              ]) ...[
                Builder(
                  builder: (context) {
                    final liste = ressources.where((doc) {
                      final data = doc.data();
                      final type = (data['type'] ?? 'Salle')
                          .toString()
                          .toLowerCase();

                      return type == categorie.toLowerCase();
                    }).toList();

                    if (liste.isEmpty) {
                      return const SizedBox.shrink();
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          categorie == 'Terrain'
                              ? '⚽ Les terrains sportifs'
                              : categorie == 'Laboratoire'
                              ? '🧪 Les laboratoires'
                              : '🏫 Les salles',
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),

                        ...liste.map((doc) {
                          final data = doc.data();
                          final nom = (data['nom'] ?? '').toString();
                          final type = (data['type'] ?? '').toString();
                          final capacite =
                          (data['capacite'] ?? 0).toString();

                          return Card(
                            color: Colors.white,
                            margin: const EdgeInsets.only(bottom: 14),
                            child: ListTile(
                              contentPadding:
                              const EdgeInsets.all(14),
                              leading: Icon(
                                getIcon(type),
                                size: 42,
                                color: const Color(0xFF2457C5),
                              ),
                              title: Text(
                                nom,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                '$type • $capacite personnes',
                              ),
                              trailing: const Icon(
                                Icons.arrow_forward_ios,
                                size: 17,
                              ),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        DetailsSallePage(
                                          nom: nom,
                                          type: type,
                                          capacite:
                                          '$capacite personnes',
                                        ),
                                  ),
                                );
                              },
                            ),
                          );
                        }),

                        const SizedBox(height: 15),
                      ],
                    );
                  },
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}