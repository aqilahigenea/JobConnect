import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../main.dart';

class RegistrationCard extends StatelessWidget {
  const RegistrationCard({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        pushNotificationService.installationId,
        pushNotificationService.authorizationStatus,
      ]),
      builder: (context, _) {
        final id = pushNotificationService.installationId.value;
        final status = pushNotificationService.authorizationStatus.value;
        return ListTile(
          dense: true,
          title: Text('Izin notifikasi: ${status?.name ?? "belum diketahui"}'),
          subtitle: SelectableText(id ?? 'Mendaftarkan perangkat ke FCM...'),
          trailing: id == null
              ? null
              : IconButton(
                  tooltip: 'Salin Installation ID',
                  icon: const Icon(Icons.copy),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: id));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Installation ID berhasil disalin'),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}