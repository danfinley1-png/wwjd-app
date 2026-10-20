import 'package:flutter/material.dart';

import 'feedback_dialog.dart';

/// Quiet "Feedback" text. Not a sidebar item.
class QuietFeedbackLink extends StatelessWidget {
  const QuietFeedbackLink({super.key, required this.screenName});

  final String screenName;

  @override
  Widget build(BuildContext context) {
    // A fixed height keeps this link from taking the scaffold's full
    // screen budget. On iPhone the reported bottom inset can be huge;
    // cap it so the link stays one line.
    final inset = MediaQuery.paddingOf(context).bottom;
    final bottom = inset > 48 ? 0.0 : inset;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SizedBox(
        height: 36,
        width: double.infinity,
        child: TextButton(
          onPressed: () => FeedbackDialog.show(
            context,
            screenName: screenName,
          ),
          style: TextButton.styleFrom(
            foregroundColor: Colors.grey.shade600,
            textStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w400,
            ),
            visualDensity: VisualDensity.compact,
          ),
          child: const Text('Feedback'),
        ),
      ),
    );
  }
}
