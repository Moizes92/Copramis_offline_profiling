import 'dart:convert';

import 'package:copramis_tool/app/core/services/endpoints/api_logger.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  test(
    'correction logging shortens nested base64 only and leaves response intact',
    () {
      final previous = debugPrint;
      final lines = <String>[];
      debugPrint = (String? message, {int? wrapWidth}) {
        lines.add(message ?? '');
      };
      addTearDown(() => debugPrint = previous);
      const file = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
      final original = jsonEncode({
        'content': [
          {
            'clientItemId': 'keep-the-full-registration-identifier',
            'payload': {
              'producer': {
                'picture': {
                  'documentName': 'keep-full-photo-name.jpg',
                  'documentBase64': file,
                },
                'farms': [
                  {
                    'photo': {'documentBase64': file},
                  },
                ],
              },
              'documents': [
                {'fileContentBase64': file},
                {'base64': 'short'},
              ],
            },
          },
        ],
        'access_token': 'secret',
      });
      final response = http.Response(original, 200);
      ApiLogger.logResponse(
        'CertificationV2',
        response,
        maxBodyLength: ApiLogger.noTruncation,
        maxBase64Length: 10,
      );
      final printed = lines.join('\n');
      expect(printed, contains('ABCDEFGHIJ… [truncated]'));
      expect(printed, isNot(contains('ABCDEFGHIJK')));
      expect(printed, contains('keep-the-full-registration-identifier'));
      expect(printed, contains('keep-full-photo-name.jpg'));
      expect(printed, contains('short'));
      expect(printed, isNot(contains('secret')));
      expect(response.body, original);
      expect(
        jsonDecode(
          response.body,
        )['content'][0]['payload']['documents'][0]['fileContentBase64'],
        file,
      );
      lines.clear();
      ApiLogger.logResponse(
        'OtherEndpoint',
        response,
        maxBodyLength: ApiLogger.noTruncation,
      );
      expect(lines.join('\n'), contains(file));
    },
  );
}
