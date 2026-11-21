import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AjouterRessourcePage extends StatefulWidget {
  const AjouterRessourcePage({super.key});

  @override
  State<AjouterRessourcePage> createState() =>
      _AjouterRessourcePageState();
}

class _AjouterRessourcePageState
    extends State<AjouterRessourcePage> {
  final nomController = TextEditingController();
  final capaciteController = TextEditingController();
  final equipementsController = TextEditingController();

  String type = 'Salle';
  String ouverture = '08:00';
  String fermeture = '18:00';
  int dureeMax = 2;
  bool isLoading = false;

  Future<void> ajouterRessource() async {
    if (nomController.text.trim().isEmpty ||
        capaciteController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Remplissez les champs obligatoires'),
        ),
      );
      return;
    }

    final capacite =
    int.tryParse(capaciteController.text.trim());

    if (capacite == null || capacite <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Capacité invalide')),
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      await FirebaseFirestore.instance
          .collection('ressources')
          .add({
        'nom': nomController.text.trim(),
        'type': type,
        'capacite': capacite,
        'equipements': equipementsController.text
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        'ouverture': ouverture,
        'fermeture': fermeture,
        'dureeMaxHeures': dureeMax,
        'actif': true,
        'creeLe': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ressource ajoutée avec succès'),
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur : $e')),
      );
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    nomController.dispose();
    capaciteController.dispose();
    equipementsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ajouter une ressource'),
        backgroundColor: const Color(0xFF2457C5),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            TextField(
              controller: nomController,
              decoration: const InputDecoration(
                labelText: 'Nom de la ressource',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 15),

            DropdownButtonFormField<String>(
              initialValue: type,
              decoration: const InputDecoration(
                labelText: 'Type de ressource',
                border: OutlineInputBorder(),
              ),
              items: ['Salle', 'Terrain', 'Laboratoire']
                  .map((item) => DropdownMenuItem(
                value: item,
                child: Text(item),
              ))
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => type = value);
                }
              },
            ),
            const SizedBox(height: 15),

            TextField(
              controller: capaciteController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Capacité',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 15),

            TextField(
              controller: equipementsController,
              decoration: const InputDecoration(
                labelText: 'Équipements (séparés par des virgules)',
                hintText: 'Projecteur, Tableau, Chaises',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 15),

            DropdownButtonFormField<String>(
              initialValue: ouverture,
              decoration: const InputDecoration(
                labelText: 'Heure d’ouverture',
                border: OutlineInputBorder(),
              ),
              items: ['07:00', '08:00', '09:00', '10:00']
                  .map((h) => DropdownMenuItem(
                value: h,
                child: Text(h),
              ))
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => ouverture = value);
                }
              },
            ),
            const SizedBox(height: 15),

            DropdownButtonFormField<String>(
              initialValue: fermeture,
              decoration: const InputDecoration(
                labelText: 'Heure de fermeture',
                border: OutlineInputBorder(),
              ),
              items: ['16:00', '17:00', '18:00', '19:00', '20:00']
                  .map((h) => DropdownMenuItem(
                value: h,
                child: Text(h),
              ))
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => fermeture = value);
                }
              },
            ),
            const SizedBox(height: 15),

            DropdownButtonFormField<int>(
              initialValue: dureeMax,
              decoration: const InputDecoration(
                labelText: 'Durée maximale de réservation',
                border: OutlineInputBorder(),
              ),
              items: [1, 2]
                  .map((d) => DropdownMenuItem(
                value: d,
                child: Text('$d heure(s)'),
              ))
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => dureeMax = value);
                }
              },
            ),
            const SizedBox(height: 25),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed:
                isLoading ? null : ajouterRessource,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2457C5),
                  foregroundColor: Colors.white,
                ),
                child: isLoading
                    ? const CircularProgressIndicator(
                  color: Colors.white,
                )
                    : const Text('Ajouter la ressource'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}