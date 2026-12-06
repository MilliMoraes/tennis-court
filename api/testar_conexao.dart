import 'dart:io';

import 'configuracao.dart';

Future<void> main() async {
  try {
    final connection = await connect();
    try {
      final result = await connection.execute('SELECT COUNT(*) FROM quadras');
      print('Conexão OK. Quadras cadastradas: ${result.first[0]}');
    } finally {
      await connection.close();
    }
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    exitCode = 1;
  } on Exception catch (error) {
    stderr.writeln('Falha na conexão ou na consulta: ${error.runtimeType}.');
    exitCode = 1;
  }
}
