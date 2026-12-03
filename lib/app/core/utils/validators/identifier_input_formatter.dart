import 'package:flutter/services.dart';

/// Normalizes pasted display separators and rejects excess digits.
/// Rejecting an overlong edit prevents changing an identifier by truncation.
TextInputFormatter identifierInputFormatter(int maxDigits) =>
    TextInputFormatter.withFunction((oldValue, newValue) {
      if (!newValue.composing.isCollapsed) return newValue;
      final text = newValue.text.replaceAll(RegExp(r'[\s-]'), '');
      if (!RegExp(r'^\d*$').hasMatch(text) || text.length > maxDigits) {
        // Existing drafts may contain invalid values. Allow users to delete
        // characters until those values fit the current input rules.
        if (newValue.text.length < oldValue.text.length) return newValue;
        return oldValue;
      }
      if (text == newValue.text) return newValue;
      return TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    });
