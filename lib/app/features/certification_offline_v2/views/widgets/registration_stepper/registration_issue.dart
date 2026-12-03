import 'package:flutter/material.dart';

typedef RegistrationIssue = ({int step, String target, String message});

class RegistrationIssueScope extends InheritedWidget {
  const RegistrationIssueScope({
    super.key,
    required this.issues,
    required this.anchorFor,
    required super.child,
  });

  final Map<String, String> issues;
  final GlobalKey Function(String) anchorFor;

  static RegistrationIssueScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RegistrationIssueScope>();

  @override
  bool updateShouldNotify(RegistrationIssueScope oldWidget) =>
      issues != oldWidget.issues;
}

class RegistrationField extends StatelessWidget {
  const RegistrationField(this.target, {super.key, required this.child});

  final String target;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = RegistrationIssueScope.of(context);
    final message = scope?.issues[target];
    return Column(
      key: scope?.anchorFor(target),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        child,
        if (message != null)
          Padding(
            padding: const EdgeInsets.only(top: 5, left: 12),
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ),
      ],
    );
  }
}

abstract class RegistrationSiteEditorState<T extends StatefulWidget>
    extends State<T> {
  Map<String, dynamic> get draftValues;
  Map<String, String> get fieldIssues;
}
