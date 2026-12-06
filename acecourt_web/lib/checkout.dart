import 'package:flutter/material.dart';

class CheckoutScreen extends StatefulWidget {
  final String reservaId;

  final Future<dynamic> Function(String metodo, bool aprovar) processar;

  const CheckoutScreen({
    super.key,
    required this.reservaId,
    required this.processar,
  });

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  String metodo = 'pix';
  bool carregando = false;
  String? status;
  String? referencia;
  String? erro;
  int? valor;
  bool? notificacaoSimulada;

  Future<void> pagar(bool aprovar) async {
    if (carregando || status == 'aprovado') return;

    setState(() {
      carregando = true;
      erro = null;
    });

    try {
      final resultado = await widget.processar(metodo, aprovar);

      if (!mounted) return;

      setState(() {
        status = resultado['status']?.toString();
        referencia = resultado['referencia']?.toString();
        valor = int.tryParse(resultado['valorCentavos'].toString());
        notificacaoSimulada = resultado['notificacaoSimulada'] == true;
      });
    } catch (e) {
      if (mounted) {
        setState(() => erro = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => carregando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final aprovado = status == 'aprovado';

    return AlertDialog(
      title: const Text('Pagamento da reserva'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Reserva nº ${widget.reservaId}'),
              const SizedBox(height: 12),

              const Text(
                'Ambiente de demonstração. '
                'Nenhuma cobrança real será realizada.',
              ),

              const SizedBox(height: 20),

              const Text(
                'Forma de pagamento',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 12),

              DropdownButtonFormField<String>(
                initialValue: metodo,
                decoration: const InputDecoration(border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'pix', child: Text('Pix')),
                  DropdownMenuItem(
                    value: 'cartao_credito',
                    child: Text('Cartão de crédito'),
                  ),
                  DropdownMenuItem(
                    value: 'cartao_debito',
                    child: Text('Cartão de débito'),
                  ),
                ],
                onChanged: carregando || aprovado
                    ? null
                    : (v) {
                        if (v != null) {
                          setState(() => metodo = v);
                        }
                      },
              ),

              const SizedBox(height: 20),

              if (carregando) const Center(child: CircularProgressIndicator()),

              if (status != null)
                Card(
                  color: aprovado ? Colors.green.shade50 : Colors.red.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Icon(
                          aprovado ? Icons.check_circle : Icons.error_outline,
                          color: aprovado ? Colors.green : Colors.red,
                          size: 36,
                        ),

                        const SizedBox(height: 8),

                        Text(
                          aprovado
                              ? 'Pagamento aprovado!'
                              : 'Pagamento recusado.',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),

                        Text(
                          aprovado
                              ? 'Reserva confirmada.'
                              : 'Tente novamente dentro do prazo.',
                        ),

                        const SizedBox(height: 8),

                        Text(
                          aprovado
                              ? (notificacaoSimulada == true
                                    ? 'Confirmação registrada no histórico do WhatsApp simulado.'
                                    : 'Nenhuma mensagem foi registrada. O consentimento para WhatsApp não foi marcado na reserva.')
                              : 'Nenhuma confirmação de reserva foi gerada porque o pagamento foi recusado.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: aprovado && notificacaoSimulada == true
                                ? Colors.green.shade800
                                : Colors.black54,
                          ),
                        ),

                        if (valor != null)
                          Text(
                            'R\$ ${(valor! / 100).toStringAsFixed(2).replaceAll('.', ',')}',
                          ),

                        if (referencia != null) SelectableText(referencia!),
                      ],
                    ),
                  ),
                ),

              if (erro != null)
                Text(erro!, style: const TextStyle(color: Colors.red)),

              if (!aprovado && !carregando) ...[
                const SizedBox(height: 16),

                FilledButton.icon(
                  onPressed: () => pagar(true),
                  icon: const Icon(Icons.payment),
                  label: const Text('Simular pagamento aprovado'),
                ),

                OutlinedButton(
                  onPressed: () => pagar(false),
                  child: const Text('Simular pagamento recusado'),
                ),
              ],
            ],
          ),
        ),
      ),

      actions: [
        TextButton(
          onPressed: carregando ? null : () => Navigator.pop(context),
          child: const Text('Fechar'),
        ),
      ],
    );
  }
}
