
import 'package:flutter/material.dart';
import 'package:firebase_ai/firebase_ai.dart';

class AssistantPage extends StatefulWidget {
  const AssistantPage({super.key});

  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends State<AssistantPage> {
  final TextEditingController messageController =
  TextEditingController();

  final ScrollController scrollController = ScrollController();

  final List<Map<String, String>> messages = [];

  late final ChatSession chat;

  bool isLoading = false;

  @override
  void initState() {
    super.initState();

    final model = FirebaseAI.googleAI().generativeModel(
      model: 'gemini-3.5-flash-lite',
      systemInstruction: Content.system(
        '''
Tu es l'assistant intelligent de l'application ReservaCampus.

ReservaCampus est une application de réservation des salles
et des terrains universitaires.

Tu aides les étudiants et les responsables concernant :
- La réservation des salles et des terrains.
- La consultation des réservations.
- La gestion des ressources.
- L'acceptation et le refus des réservations.
- L'utilisation du QR Code.
- Le fonctionnement général de l'application.

Réponds clairement et simplement.
Tu peux répondre en français, en arabe ou en tunisien
selon la langue utilisée par l'utilisateur.

Ne prétends jamais consulter les réservations réelles
ou les données Firebase de l'utilisateur.
Si une information n'est pas disponible, explique-le.
        ''',
      ),
    );

    chat = model.startChat();
  }

  Future<void> envoyerMessage() async {
    final question = messageController.text.trim();

    if (question.isEmpty || isLoading) return;

    setState(() {
      messages.add({
        'role': 'user',
        'text': question,
      });

      isLoading = true;
    });

    messageController.clear();
    faireDefiler();

    try {
      final response = await chat.sendMessage(
        Content.text(question),
      );

      if (!mounted) return;

      setState(() {
        messages.add({
          'role': 'assistant',
          'text': response.text ??
              "Je n'ai pas pu générer une réponse.",
        });
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        messages.add({
          'role': 'assistant',
          'text':
          "Une erreur est survenue. Vérifiez votre connexion "
              "Internet et la configuration Firebase AI Logic.\n\n"
              "Détail : $e",
        });
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
        faireDefiler();
      }
    }
  }

  void faireDefiler() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    messageController.dispose();
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: const Text(
          'Assistant IA',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF2457C5),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(
            child: messages.isEmpty
                ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.smart_toy,
                    size: 75,
                    color: Color(0xFF2457C5),
                  ),
                  SizedBox(height: 15),
                  Text(
                    'Bonjour !',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Comment puis-je vous aider ?',
                    style: TextStyle(color: Colors.grey),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Posez vos questions sur les réservations.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
                : ListView.builder(
              controller: scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: messages.length + (isLoading ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == messages.length) {
                  return const Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                final message = messages[index];
                final isUser = message['role'] == 'user';

                return Align(
                  alignment: isUser
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    padding: const EdgeInsets.all(14),
                    constraints: const BoxConstraints(
                      maxWidth: 290,
                    ),
                    decoration: BoxDecoration(
                      color: isUser
                          ? const Color(0xFF2457C5)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      message['text']!,
                      style: TextStyle(
                        color: isUser
                            ? Colors.white
                            : Colors.black87,
                        fontSize: 15,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            color: Colors.white,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: messageController,
                    enabled: !isLoading,
                    decoration: InputDecoration(
                      hintText: 'Écrire votre question...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                    ),
                    onSubmitted: (_) => envoyerMessage(),
                  ),
                ),
                const SizedBox(width: 8),
                CircleAvatar(
                  backgroundColor: const Color(0xFF2457C5),
                  child: IconButton(
                    onPressed: isLoading ? null : envoyerMessage,
                    icon: const Icon(
                      Icons.send,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}