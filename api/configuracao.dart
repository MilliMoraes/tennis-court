import 'dart:io';

import 'package:postgres/postgres.dart';

final env = Platform.environment;

int configuredPort(String name, String value) {
  final port = int.tryParse(value);
  if (port == null || port < 1 || port > 65535) {
    throw FormatException('$name deve ser uma porta entre 1 e 65535.');
  }
  return port;
}

Future<Connection> connect() async {
  final password = env['ACECOURT_DB_SENHA'];
  if (password == null || password.isEmpty) {
    throw const FormatException('Informe ACECOURT_DB_SENHA.');
  }
  final host = env['ACECOURT_DB_HOST'] ?? '127.0.0.1';
  final local = const {'localhost', '127.0.0.1', '::1'}.contains(host);
  final sslMode = switch (env['ACECOURT_DB_SSL'] ??
      (local ? 'disable' : 'verify-full')) {
    'disable' => SslMode.disable,
    'require' => SslMode.require,
    'verify-full' => SslMode.verifyFull,
    _ => throw const FormatException(
      'ACECOURT_DB_SSL deve ser disable, require ou verify-full.',
    ),
  };
  final certificate = env['ACECOURT_DB_CERTIFICADO'];
  final securityContext = certificate == null
      ? null
      : (SecurityContext(withTrustedRoots: true)
          ..setTrustedCertificates(certificate));
  return Connection.open(
    Endpoint(
      host: host,
      port: configuredPort(
        'ACECOURT_DB_PORTA',
        env['ACECOURT_DB_PORTA'] ?? '5432',
      ),
      database: env['ACECOURT_DB_NOME'] ?? 'acecourt',
      username: env['ACECOURT_DB_USUARIO'] ?? 'postgres',
      password: password,
    ),
    settings: ConnectionSettings(
      sslMode: sslMode,
      securityContext: securityContext,
      connectTimeout: const Duration(seconds: 10),
    ),
  );
}

Set<String> parseCorsOrigins() {
  final origins = <String>{};
  for (final value in (env['ACECOURT_API_ORIGENS'] ?? '').split(',')) {
    final input = value.trim();
    if (input.isEmpty) continue;
    final uri = Uri.tryParse(input);
    if (uri == null ||
        !const {'http', 'https'}.contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw FormatException(
        'Informe apenas origens completas em ACECOURT_API_ORIGENS: $input',
      );
    }
    origins.add(uri.origin);
  }
  return origins;
}

bool allowsCors(String origin, Set<String> origins) {
  if (origins.contains(origin)) return true;
  final uri = Uri.tryParse(origin);
  return origins.isEmpty &&
      uri != null &&
      uri.scheme == 'http' &&
      const {'localhost', '127.0.0.1', '::1'}.contains(uri.host) &&
      uri.origin == origin;
}
