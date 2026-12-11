import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/admin_provider.dart';
import '../../utils/credential_share.dart';
import '../../utils/error_messages.dart';
import '../../widgets/common.dart';

/// Bottom sheet for sharing a user's credentials: copy the composed message,
/// or email it to the user's profile address via the admin-users function.
/// [password] is the credential being shared (freshly created/reset, or the
/// employee number used as the initial password for existing users).
Future<void> showShareCredentialsSheet(
  BuildContext context,
  WidgetRef ref, {
  required String userId,
  required String fullName,
  required String email,
  required String employeeNumber,
  required String password,
  String? appBaseUrl,
  VoidCallback? onRequestResetPassword,
}) {
  final usable = CredentialShare.isUsablePassword(password);
  final message = CredentialShare.build(
    fullName: fullName,
    employeeNumber: employeeNumber,
    password: password,
    appBaseUrl: appBaseUrl,
  );
  var busy = false;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (ctx, setSheetState) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Bagikan kredensial',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text('$fullName — $email'),
              const SizedBox(height: 16),
              if (!usable) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(ctx).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.warning_amber,
                        color: Theme.of(ctx).colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Password awal dari employee number tidak memenuhi '
                          'kebijakan password. Buat password/PIN baru lewat '
                          'Reset password terlebih dahulu, lalu bagikan.',
                          style: TextStyle(
                            color: Theme.of(ctx).colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SelectableText(message),
              ),
              const SizedBox(height: 16),
              if (!usable && onRequestResetPassword != null)
                FilledButton.icon(
                  onPressed: busy
                      ? null
                      : () {
                          Navigator.pop(sheetContext);
                          onRequestResetPassword();
                        },
                  icon: const Icon(Icons.lock_reset),
                  label: const Text('Reset password'),
                )
              else ...[
                FilledButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          await Clipboard.setData(ClipboardData(text: message));
                          if (context.mounted) {
                            showSnack(context, 'Kredensial disalin');
                          }
                        },
                  icon: const Icon(Icons.copy),
                  label: const Text('Salin kredensial'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: busy || !usable
                      ? null
                      : () async {
                          setSheetState(() => busy = true);
                          try {
                            await ref
                                .read(adminActionsProvider)
                                .sendCredentialsEmail(userId, password);
                            if (sheetContext.mounted) {
                              Navigator.pop(sheetContext);
                            }
                            if (context.mounted) {
                              showSnack(
                                context,
                                'Kredensial terkirim ke email user',
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              showSnack(context, friendlyError(e), error: true);
                            }
                          } finally {
                            if (sheetContext.mounted) {
                              setSheetState(() => busy = false);
                            }
                          }
                        },
                  icon: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.email_outlined),
                  label: Text('Kirim ke email user'),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
