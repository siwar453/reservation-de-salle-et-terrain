import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class GererRessourcesPage extends StatelessWidget {
  const GererRessourcesPage({super.key});

  final Color bleu = const Color(0xFF2457C5);

  Future<void> modifierRessource(
      BuildContext context,
      String id,
      Map<String, dynamic> data,
      ) async {
    final nomController =
    TextEditingController(text: data['nom']?.toString() ?? '');
    final capaciteController =
    TextEditingController(text: data['capacite']?.toString() ?? '');
    final equipementsController = TextEditingController(
      text: (data['equipements'] as List<dynamic>? ?? []).join(', '),
    );
    final ouvertureController =
    TextEditingController(text: data['ouverture']?.toString() ?? '08:00');
    final fermetureController =
    TextEditingController(text: data['fermeture']?.toString() ?? '18:00');
    final dureeController = TextEditingController(
      text: data['dureeMaxHeures']?.toString() ?? '2',
    );

    String type = data['type']?.toString() ?? 'Salle';

    try {
      await showDialog(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Modifier la ressource'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nomController,
                    decoration: const InputDecoration(labelText: 'Nom'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue:
                    ['Salle', 'Terrain', 'Laboratoire'].contains(type)
                        ? type
                        : 'Salle',
                    decoration: const InputDecoration(labelText: 'Type'),
                    items: ['Salle', 'Terrain', 'Laboratoire']
                        .map((e) => DropdownMenuItem(
                      value: e,
                      child: Text(e),
                    ))
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => type = value);
                      }
                    },
                  ),
                  TextField(
                    controller: capaciteController,
                    keyboardType: TextInputType.number,
                    decoration:
                    const InputDecoration(labelText: 'Capacité'),
                  ),
                  TextField(
                    controller: equipementsController,
                    decoration: const InputDecoration(
                      labelText: 'Équipements (séparés par virgule)',
                    ),
                  ),
                  TextField(
                    controller: ouvertureController,
                    decoration:
                    const InputDecoration(labelText: 'Ouverture (08:00)'),
                  ),
                  TextField(
                    controller: fermetureController,
                    decoration:
                    const InputDecoration(labelText: 'Fermeture (18:00)'),
                  ),
                  TextField(
                    controller: dureeController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Durée maximale (heures)',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final capacite =
                  int.tryParse(capaciteController.text.trim());
                  final duree =
                  int.tryParse(dureeController.text.trim());

                  if (nomController.text.trim().isEmpty ||
                      capacite == null ||
                      capacite <= 0 ||
                      duree == null ||
                      duree <= 0) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      const SnackBar(
                        content: Text('Vérifiez les champs obligatoires'),
                      ),
                    );
                    return;
                  }

                  try {
                    await FirebaseFirestore.instance
                        .collection('ressources')
                        .doc(id)
                        .update({
                      'nom': nomController.text.trim(),
                      'type': type,
                      'capacite': capacite,
                      'equipements': equipementsController.text
                          .split(',')
                          .map((e) => e.trim())
                          .where((e) => e.isNotEmpty)
                          .toList(),
                      'ouverture': ouvertureController.text.trim(),
                      'fermeture': fermetureController.text.trim(),
                      'dureeMaxHeures': duree,
                    });

                    if (dialogContext.mounted) {
                      Navigator.pop(dialogContext);
                    }
                  } catch (e) {
                    if (dialogContext.mounted) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        SnackBar(content: Text('Erreur: $e')),
                      );
                    }
                  }
                },
                child: const Text('Enregistrer'),
              ),
            ],
          ),
        ),
      );
    } finally {
      nomController.dispose();
      capaciteController.dispose();
      equipementsController.dispose();
      ouvertureController.dispose();
      fermetureController.dispose();
      dureeController.dispose();
    }
  }

  Future<void> supprimerRessource(
      BuildContext context,
      String id,
      String nom,
      ) async {
    final confirmer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer la ressource ?'),
        content: Text('Voulez-vous vraiment supprimer $nom ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirmer == true) {
      try {
        await FirebaseFirestore.instance
            .collection('ressources')
            .doc(id)
            .delete();
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erreur: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gérer les ressources'),
        backgroundColor: bleu,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream:
        FirebaseFirestore.instance.collection('ressources').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Erreur de chargement des ressources'),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final ressources = snapshot.data?.docs ?? [];

          if (ressources.isEmpty) {
            return const Center(
              child: Text('Aucune ressource enregistrée'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: ressources.length,
            itemBuilder: (context, index) {
              final doc = ressources[index];
              final data = doc.data();
              final nom = data['nom']?.toString() ?? 'Sans nom';
              final type = data['type']?.toString() ?? 'Salle';
              final capacite = data['capacite']?.toString() ?? '0';
              final actif = data['actif'] == true;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: Icon(
                    type == 'Terrain'
                        ? Icons.sports_soccer
                        : type == 'Laboratoire'
                        ? Icons.science
                        : Icons.meeting_room,
                    color: bleu,
                    size: 32,
                  ),
                  title: Text(
                    nom,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '$type • $capacite personnes\n'
                        'Statut: ${actif ? "Active" : "Inactive"}',
                  ),
                  isThreeLine: true,
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) async {
                      if (value == 'modifier') {
                        await modifierRessource(context, doc.id, data);
                      } else if (value == 'supprimer') {
                        await supprimerRessource(context, doc.id, nom);
                      } else if (value == 'statut') {
                        await FirebaseFirestore.instance
                            .collection('ressources')
                            .doc(doc.id)
                            .update({'actif': !actif});
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'modifier',
                        child: Text('Modifier'),
                      ),
                      PopupMenuItem(
                        value: 'statut',
                        child: Text(actif ? 'Désactiver' : 'Activer'),
                      ),
                      const PopupMenuItem(
                        value: 'supprimer',
                        child: Text('Supprimer'),
                      ),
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