import 'package:material_ui/material_ui.dart';

typedef RegistrationIssue = ({int step, String target, String message});

class RegistrationIssueScope extends InheritedWidget {
  const RegistrationIssueScope({
    super.key,
    required this.issues,
    required this.anchorFor,
    required super.child,
    this.showAll = false,
  });

  final Map<String, String> issues;
  final GlobalKey Function(String) anchorFor;
  final bool showAll;

  static RegistrationIssueScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RegistrationIssueScope>();

  @override
  bool updateShouldNotify(RegistrationIssueScope oldWidget) =>
      issues != oldWidget.issues || showAll != oldWidget.showAll;
}

class RegistrationField extends StatefulWidget {
  const RegistrationField(this.target, {super.key, required this.child});

  final String target;
  final Widget child;

  @override
  State<RegistrationField> createState() => _RegistrationFieldState();
}

class _RegistrationFieldState extends State<RegistrationField> {
  bool _touched = false;

  @override
  Widget build(BuildContext context) {
    final scope = RegistrationIssueScope.of(context);
    final message = _touched || scope?.showAll == true
        ? scope?.issues[widget.target]
        : null;
    return Focus(
      onFocusChange: (focused) {
        if (!focused && mounted) setState(() => _touched = true);
      },
      child: Column(
        key: scope?.anchorFor(widget.target),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          widget.child,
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
      ),
    );
  }
}

abstract class RegistrationSiteEditorState<T extends StatefulWidget>
    extends State<T> {
  Map<String, dynamic> get draftValues;
  Map<String, String> get fieldIssues;
}
