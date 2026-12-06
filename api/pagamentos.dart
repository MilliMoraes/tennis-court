
import 'dart:math';

class ConfigPagamento {
  static const bool modoSimulacao = true;

  static const List<String> metodosPermitidos = [
    'pix',
    'cartao_credito',
    'cartao_debito',
  ];

  static const List<String> statusPermitidos = [
    'pendente',
    'aprovado',
    'recusado',
    'expirado',
  ];

  static const Duration prazoPagamento =
      Duration(minutes: 15);

  static bool metodoValido(String metodo) {
    return metodosPermitidos.contains(metodo);
  }

  static bool statusValido(String status) {
    return statusPermitidos.contains(status);
  }
}

class ResultadoPagamento {
  final String referencia;
  final String status;

  const ResultadoPagamento({
    required this.referencia,
    required this.status,
  });
}

class ServicoPagamento {
  static ResultadoPagamento processar({
    required String metodo,
    required int valorCentavos,
    required bool simularAprovacao,
  }) {
    if (!ConfigPagamento.metodoValido(metodo)) {
      throw ArgumentError('Método de pagamento inválido.');
    }

    if (valorCentavos < 0) {
      throw ArgumentError('Valor de pagamento inválido.');
    }

    if (!ConfigPagamento.modoSimulacao) {
      throw StateError('Provedor real não configurado.');
    }

    final random = Random.secure();

    final identificador = List.generate(
      16,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();

    return ResultadoPagamento(
      referencia: 'SIM-$identificador',
      status: simularAprovacao
          ? 'aprovado'
          : 'recusado',
    );
  }
}
