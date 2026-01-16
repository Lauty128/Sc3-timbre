import 'package:flutter/material.dart';

/// Card de usuario rastreado
class UserCard extends StatelessWidget {
  final String name;
  final String distance;

  const UserCard({super.key, required this.name, required this.distance});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.person_pin_circle, size: 36),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Está a $distance de tu distancia',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            const Icon(Icons.notifications_active),
          ],
        ),
      ),
    );
  }
}
