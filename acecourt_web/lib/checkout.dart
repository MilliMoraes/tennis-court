import 'package:flutter/material.dart';

class CheckoutScreen extends StatefulWidget {
  final String reservaId;

  final int? valorCentavos;

  final Future<dynamic> Function(
    String metodo,
    bool aprovar,
  ) processar;

  const CheckoutScreen({
    super.key,
    required this.reservaId,
    required this.processar,
    required this.valorCentavos,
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

  Widget _opcaoPagamento(
    String codigo,
    String titulo,
    String descricao,
    IconData icone,
  ) {
    final selecionado = metodo == codigo;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: carregando || status == 'aprovado'
          ? null
          : () {
              setState(() => metodo = codigo);
            },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selecionado
              ? const Color(0xFFE6EFE7)
              : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selecionado
                ? const Color(0xFF14513E)
                : const Color(0xFFD5DED5),
            width: selecionado ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icone,
              color: const Color(0xFF14513E),
              size: 28,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    descricao,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selecionado
                  ? Icons.check_circle
                  : Icons.radio_button_unchecked,
              color: const Color(0xFF14513E),
            ),
          ],
        ),
      ),
    );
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

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFE6EFE7),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFD5DED5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Valor da reserva',
                      style: TextStyle(
                        color: Color(0xFF14513E),
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.valorCentavos == null
                          ? 'Valor indisponível'
                          : 'R\$ ${(widget.valorCentavos! / 100).toStringAsFixed(2).replaceAll('.', ',')}',
                      style: const TextStyle(
                        color: Color(0xFF14513E),
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '1 hora de reserva',
                      style: TextStyle(
                        color: Colors.black54,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),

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


_opcaoPagamento(
  'pix',
  'Pix',
  'Pagamento instantâneo',
  Icons.qr_code,
),

const SizedBox(height: 8),

_opcaoPagamento(
  'cartao_credito',
  'Cartão de crédito',
  'Pagamento com crédito',
  Icons.credit_card,
),

const SizedBox(height: 8),

_opcaoPagamento(
  'cartao_debito',
  'Cartão de débito',
  'Pagamento com débito',
  Icons.account_balance_wallet,
),

const SizedBox(height: 16),

if (metodo == 'pix')
  Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: const Color(0xFFEAF2EB),
      borderRadius: BorderRadius.circular(16),
    ),
    child: const Column(
      children: [
        Icon(
          Icons.qr_code_2,
          size: 80,
          color: Color(0xFF14513E),
        ),
        SizedBox(height: 10),
        Text(
          'Pix demonstrativo',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Nenhuma transferência real será realizada.',
          textAlign: TextAlign.center,
        ),
      ],
    ),
  )
else
  Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [
          Color(0xFF14513E),
          Color(0xFF0D3B2E),
        ],
      ),
      borderRadius: BorderRadius.circular(18),
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment:
              MainAxisAlignment.spaceBetween,
          children: [
            Icon(
              Icons.credit_card,
              color: Colors.white,
              size: 32,
            ),
            Text(
              'AceCourt',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ],
        ),
        SizedBox(height: 20),
        Text(
          'CARTÃO DEMONSTRATIVO',
          style: TextStyle(
            color: Colors.white70,
            fontSize: 11,
          ),
        ),
        SizedBox(height: 8),
        Text(
          '••••  ••••  ••••  1234',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            letterSpacing: 1,
          ),
        ),
        SizedBox(height: 20),
        Text(
          'CLIENTE TESTE',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Validade: 12/30',
          style: TextStyle(
            color: Colors.white70,
          ),
        ),
      ],
    ),
  ),

const SizedBox(height: 10),

const Text(
  'Utilize somente dados fictícios. '
  'Este pagamento é uma simulação.',
  style: TextStyle(
    fontSize: 12,
    color: Colors.grey,
  ),
  textAlign: TextAlign.center,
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

                const SizedBox(height: 10),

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
