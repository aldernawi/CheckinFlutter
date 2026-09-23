import 'package:url_launcher/url_launcher.dart';

typedef ExternalUrlLaunch =
    Future<bool> Function(Uri uri, {required LaunchMode mode});

abstract final class AppExternalLinks {
  static final privacy = Uri.parse('https://madatech.ly/privacy.html');
  static final support = Uri.parse('https://madatech.ly/support.html');
  static final deleteAccount = Uri.parse(
    'https://madatech.ly/delete-account.html',
  );
}

class ExternalLinkService {
  ExternalLinkService({ExternalUrlLaunch? launch})
    : _launch = launch ?? _launchExternally;

  final ExternalUrlLaunch _launch;

  Future<bool> open(Uri uri) async {
    try {
      return await _launch(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _launchExternally(Uri uri, {required LaunchMode mode}) =>
      launchUrl(uri, mode: mode);
}
