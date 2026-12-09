import 'dart:convert';
import 'dart:io';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

const String _latestReleaseApi =
    'https://api.github.com/repos/Jnyananjan/PassPrint/releases/latest';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.tagName,
    required this.downloadUrl,
  });

  final String tagName;
  final String downloadUrl;
}

/// Returns true when [candidateTag] (e.g. "v1.0.12") is newer than [currentVersion] ("1.0.0").
bool isNewerVersion(String candidateTag, String currentVersion) {
  List<int> parse(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^v'), '').split('+').first;
    return cleaned.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  }

  final next = parse(candidateTag);
  final curr = parse(currentVersion);
  final len = next.length > curr.length ? next.length : curr.length;

  for (var i = 0; i < len; i++) {
    final n = i < next.length ? next[i] : 0;
    final c = i < curr.length ? curr[i] : 0;
    if (n > c) return true;
    if (n < c) return false;
  }
  return false;
}

/// Checks GitHub Releases for a newer APK. Returns null if up-to-date or offline.
Future<AppUpdateInfo?> checkForAppUpdate() async {
  final info = await PackageInfo.fromPlatform();
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);

  try {
    final req = await client.getUrl(Uri.parse(_latestReleaseApi));
    req.headers.set(HttpHeaders.userAgentHeader, 'PassPrint-App');
    req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');

    final res = await req.close().timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) return null;

    final body = await utf8.decodeStream(res);
    final jsonMap = jsonDecode(body) as Map<String, dynamic>;
    final tagName = (jsonMap['tag_name'] as String?) ?? '';
    if (tagName.isEmpty || !isNewerVersion(tagName, info.version)) {
      return null;
    }

    final assets = (jsonMap['assets'] as List<dynamic>?) ?? const [];
    for (final raw in assets) {
      final asset = raw as Map<String, dynamic>;
      final name = (asset['name'] as String?) ?? '';
      final url = (asset['browser_download_url'] as String?) ?? '';
      if (name.endsWith('.apk') && url.isNotEmpty) {
        return AppUpdateInfo(tagName: tagName, downloadUrl: url);
      }
    }
    return null;
  } catch (_) {
    // Offline or rate-limited: fail silently so offline photo printing never breaks.
    return null;
  } finally {
    client.close();
  }
}

/// Downloads the APK to temp storage with progress and opens Android's package installer.
Future<void> downloadAndInstallApk(
  String downloadUrl,
  void Function(double? progress) onProgress,
) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final req = await client.getUrl(Uri.parse(downloadUrl));
    req.headers.set(HttpHeaders.userAgentHeader, 'PassPrint-App');

    final res = await req.close();
    if (res.statusCode != 200) {
      throw HttpException('Download failed (HTTP ${res.statusCode})');
    }

    final total = res.contentLength;
    final dir = await getTemporaryDirectory();
    final apkFile = File('${dir.path}/passprint-update.apk');
    final sink = apkFile.openWrite();

    var received = 0;
    await for (final chunk in res) {
      sink.add(chunk);
      received += chunk.length;
      onProgress(total > 0 ? (received / total).clamp(0.0, 1.0) : null);
    }
    await sink.close();

    final result = await OpenFilex.open(
      apkFile.path,
      type: 'application/vnd.android.package-archive',
    );
    if (result.type == ResultType.permissionDenied) {
      throw Exception(
        'Allow "Install unknown apps" for PassPrint in Android Settings, then try again.',
      );
    }
    if (result.type != ResultType.done) {
      throw Exception(
        '${result.message}. Note: updates only install over APKs signed with the same key.',
      );
    }
  } finally {
    client.close();
  }
}
