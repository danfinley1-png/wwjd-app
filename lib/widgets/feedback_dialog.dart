import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_colors.dart';
import '../core/providers/app_providers.dart';
import '../core/services/app_feedback_service.dart';
import '../models/app_feedback.dart';

/// Shared Feedback dialog. Stores the typed note and, if asked, the screen name.
class FeedbackDialog extends ConsumerStatefulWidget {
  const FeedbackDialog({super.key, required this.screenName});

  final String screenName;

  static Future<void> show(
    BuildContext context, {
    required String screenName,
  }) {
    return showDialog<void>(
      context: context,
      builder: (context) => FeedbackDialog(screenName: screenName),
    );
  }

  @override
  ConsumerState<FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends ConsumerState<FeedbackDialog> {
  final _noteController = TextEditingController();
  AppFeedbackType? _type;
  bool _includeScreen = false;
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final type = _type;
    if (type == null) {
      setState(() => _error = 'Choose a type.');
      return;
    }
    if (_noteController.text.trim().isEmpty) {
      setState(() => _error = 'Enter a short note.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref.read(appFeedbackServiceProvider).submit(
            type: type,
            note: _noteController.text,
            screen: _includeScreen ? widget.screenName : null,
          );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _sent = true;
      });
    } on ArgumentError catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message?.toString() ?? 'Enter a short note.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not send feedback.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(authStateProvider).valueOrNull != null;

    return AlertDialog(
      title: const Text('Feedback'),
      content: _sent
          ? const Text(AppFeedbackService.confirmationMessage)
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<AppFeedbackType>(
                    initialValue: _type,
                    decoration: const InputDecoration(
                      labelText: 'Type',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final type in AppFeedbackType.values)
                        DropdownMenuItem(
                          value: type,
                          child: Text(type.label),
                        ),
                    ],
                    onChanged: _busy || !signedIn
                        ? null
                        : (value) => setState(() => _type = value),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _noteController,
                    maxLength: AppFeedback.maxNoteLength,
                    maxLines: 4,
                    enabled: signedIn && !_busy,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Note',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _includeScreen,
                    onChanged: _busy || !signedIn
                        ? null
                        : (value) =>
                            setState(() => _includeScreen = value ?? false),
                    title: const Text('Include the screen I was on'),
                  ),
                  if (!signedIn)
                    const Text('Sign in to send feedback.'),
                  if (_error != null)
                    Text(_error!, style: TextStyle(color: Colors.red.shade800)),
                ],
              ),
            ),
      actions: _sent
          ? [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close'),
              ),
            ]
          : [
              TextButton(
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: signedIn && !_busy ? _send : null,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryMaroon,
                  foregroundColor: Colors.white,
                ),
                child: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Send'),
              ),
            ],
    );
  }
}
