import 'package:checkin_flutter/core/services/external_link_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  test('publishes the approved privacy, support, and deletion web pages', () {
    expect(
      AppExternalLinks.privacy,
      Uri.parse('https://madatech.ly/privacy.html'),
    );
    expect(
      AppExternalLinks.support,
      Uri.parse('https://madatech.ly/support.html'),
    );
    expect(
      AppExternalLinks.deleteAccount,
      Uri.parse('https://madatech.ly/delete-account.html'),
    );
  });

  test('reports a launcher failure without throwing', () async {
    LaunchMode? usedMode;
    final service = ExternalLinkService(
      launch: (_, {required mode}) async {
        usedMode = mode;
        return false;
      },
    );

    expect(await service.open(AppExternalLinks.support), isFalse);
    expect(usedMode, LaunchMode.externalApplication);
  });

  test('converts a launcher exception to a failure result', () async {
    final service = ExternalLinkService(
      launch: (_, {required mode}) async => throw StateError('Unavailable'),
    );

    expect(await service.open(AppExternalLinks.privacy), isFalse);
  });
}
