import 'package:flutter/material.dart';

typedef DemoConsulta = Future<dynamic> Function(String rota);

class TestesDemonstracaoScreen extends StatefulWidget {
  final DemoConsulta consultar;

  const TestesDemonstracaoScreen({super.key, required this.consultar});

  @override
  State<TestesDemonstracaoScreen> createState() =>
      _TestesDemonstracaoScreenState();
}

class _Cenario {
  final String titulo;
  final String explicacao;
  final String eventoPagamento;
  final String statusFinal;
  final List<String> tiposNotificacao;
  final String resultadoSemMensagem;

  const _Cenario({
    required this.titulo,
    required this.explicacao,
    required this.eventoPagamento,
    required this.statusFinal,
    required this.tiposNotificacao,
    required this.resultadoSemMensagem,
  });
}

class _TestesDemonstracaoScreenState extends State<TestesDemonstracaoScreen> {
  static const Map<int, _Cenario> cenarios = {
    12: _Cenario(
      titulo: 'Pagamento aprovado e cancelamento',
      explicacao:
          'O pagamento foi aprovado. A confirmação foi registrada e, depois, '
          'o cancelamento gerou um segundo aviso.',
      eventoPagamento: 'pagamento_aprovado',
      statusFinal: 'cancelada',
      tiposNotificacao: ['reserva_confirmada', 'reserva_cancelada'],
      resultadoSemMensagem: '',
    ),
    13: _Cenario(
      titulo: 'Pagamento recusado',
      explicacao:
          'O pagamento foi recusado. Nenhuma confirmação foi registrada. '
          'Como o prazo de 15 minutos terminou, a reserva aparece como expirada.',
      eventoPagamento: 'pagamento_recusado',
      statusFinal: 'expirada',
      tiposNotificacao: [],
      resultadoSemMensagem:
          'Resultado esperado: nenhuma confirmação, porque o pagamento foi recusado. '
          'A reserva expirou posteriormente após o prazo de pagamento.',
    ),
    14: _Cenario(
      titulo: 'Pagamento aprovado sem consentimento',
      explicacao:
          'O pagamento foi aprovado, mas o cliente não autorizou avisos por '
          'WhatsApp. A reserva é confirmada sem gerar mensagem.',
      eventoPagamento: 'pagamento_aprovado',
      statusFinal: 'confirmada',
      tiposNotificacao: [],
      resultadoSemMensagem: 'Resultado esperado: nenhuma mensagem, porque não houve consentimento.',
    ),
  };

  int selecionada = 12;
  bool carregando = true;
  String? erro;
  List<Map<String, dynamic>> reservas = [];
  List<Map<String, dynamic>> notificacoes = [];
  List<Map<String, dynamic>> auditoria = [];

  List<Map<String, dynamic>> comoLista(dynamic valor) {
    if (valor is! List) return [];
    return valor
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  String texto(dynamic valor) => valor?.toString() ?? '';

  @override
  void initState() {
    super.initState();
    atualizar();
  }

  Future<void> atualizar() async {
    setState(() {
      carregando = true;
      erro = null;
    });

    try {
      final resultados = await Future.wait([
        widget.consultar('/proprietario/reservas'),
        widget.consultar('/proprietario/notificacoes'),
        widget.consultar('/proprietario/auditoria'),
      ]);

      if (!mounted) return;

      setState(() {
        reservas = comoLista(resultados[0]);
        notificacoes = comoLista(resultados[1]);
        auditoria = comoLista(resultados[2]);
      });
    } catch (e) {
      if (mounted) setState(() => erro = e.toString());
    } finally {
      if (mounted) setState(() => carregando = false);
    }
  }

  List<Map<String, dynamic>> filtrar(
    List<Map<String, dynamic>> origem,
    String campo,
    int id,
  ) {
    return origem.where((item) => texto(item[campo]) == id.toString()).toList();
  }

  String nomeEvento(String tipo) {
    switch (tipo) {
      case 'pagamento_aprovado':
        return 'Pagamento aprovado';
      case 'pagamento_recusado':
        return 'Pagamento recusado';
      case 'reserva_cancelada':
        return 'Reserva cancelada';
      case 'reserva_confirmada':
        return 'Reserva confirmada';
      default:
        return tipo.replaceAll('_', ' ');
    }
  }

  String nomeStatus(String status) {
    switch (status) {
      case 'confirmada':
        return 'Confirmada';
      case 'cancelada':
        return 'Cancelada';
      case 'pendente':
        return 'Pendente';
      case 'expirada':
        return 'Expirada';
      case 'concluida':
        return 'Concluída';
      default:
        return status;
    }
  }

  String dataHora(dynamic valor) {
    final data = DateTime.tryParse(texto(valor));
    if (data == null) return texto(valor);
    final local = data.toLocal();
    String dois(int n) => n.toString().padLeft(2, '0');
    return '${dois(local.day)}/${dois(local.month)}/${local.year} '
        'às ${dois(local.hour)}:${dois(local.minute)}';
  }

  Widget linha(String titulo, String valor, {Color? cor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 145,
            child: Text(
              titulo,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Text(valor, style: TextStyle(color: cor)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cenario = cenarios[selecionada]!;
    final reserva = reservas.cast<Map<String, dynamic>?>().firstWhere(
      (item) => texto(item?['id']) == selecionada.toString(),
      orElse: () => null,
    );
    final mensagens = filtrar(notificacoes, 'reserva_id', selecionada);
    final eventos = filtrar(auditoria, 'reserva_id', selecionada);

    final pagamentoOk = eventos.any(
      (evento) => texto(evento['tipo']) == cenario.eventoPagamento,
    );
    final statusOk =
        reserva != null && texto(reserva['status']) == cenario.statusFinal;
    final tiposEncontrados = mensagens.map((m) => texto(m['tipo'])).toSet();
    final mensagensOk =
        mensagens.length == cenario.tiposNotificacao.length &&
        tiposEncontrados.containsAll(cenario.tiposNotificacao);
    final aprovado = reserva != null && pagamentoOk && statusOk && mensagensOk;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Testes demonstrativos'),
        actions: [
          IconButton(
            onPressed: carregando ? null : atualizar,
            icon: const Icon(Icons.refresh),
            tooltip: 'Atualizar dados',
          ),
        ],
      ),
      body: carregando
          ? const Center(child: CircularProgressIndicator())
          : erro != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  erro!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'Validação visual dos cenários',
                  style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Selecione uma reserva para conferir o resultado '
                  'registrado no banco de dados. Reservas expiradas '
                  'continuam visíveis no histórico. Esta tela é somente '
                  'demonstrativa e não envia mensagens reais.',
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final id in cenarios.keys)
                      ChoiceChip(
                        label: Text('Reserva $id'),
                        selected: selecionada == id,
                        onSelected: (_) => setState(() {
                          selecionada = id;
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Reserva nº $selecionada',
                                style: const TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            if (reserva != null)
                              Chip(
                                avatar: Icon(
                                  aprovado
                                      ? Icons.check_circle
                                      : Icons.error_outline,
                                  size: 17,
                                  color: aprovado
                                      ? Colors.green.shade800
                                      : Colors.red.shade800,
                                ),
                                label: Text(aprovado ? 'APROVADO' : 'REVISAR'),
                                backgroundColor: aprovado
                                    ? Colors.green.shade50
                                    : Colors.red.shade50,
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          cenario.titulo,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(cenario.explicacao),
                        const Divider(height: 26),
                        if (reserva == null) ...[
                          const Icon(
                            Icons.warning_amber_rounded,
                            size: 38,
                            color: Colors.orange,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Reserva não encontrada para o proprietário autenticado.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Entre com a conta que administra a quadra '
                            '01 - Central (teste), usada na criação dos '
                            'registros 12, 13 e 14.',
                            textAlign: TextAlign.center,
                          ),
                        ] else ...[
                          linha('Cliente', texto(reserva['nome_cliente'])),
                          linha('Quadra', texto(reserva['quadra'])),
                          linha(
                            'Status atual',
                            nomeStatus(texto(reserva['status'])),
                            cor: statusOk ? Colors.green.shade800 : Colors.red,
                          ),
                          linha(
                            'Status esperado',
                            nomeStatus(cenario.statusFinal),
                            cor: Colors.blueGrey.shade700,
                          ),
                          linha(
                            'Evento de pagamento',
                            pagamentoOk
                                ? nomeEvento(cenario.eventoPagamento)
                                : 'Evento esperado não encontrado',
                            cor: pagamentoOk
                                ? Colors.green.shade800
                                : Colors.red,
                          ),
                          linha(
                            'Mensagens registradas',
                            mensagens.length.toString(),
                            cor: mensagensOk
                                ? Colors.green.shade800
                                : Colors.red,
                          ),
                          const SizedBox(height: 12),
                          if (mensagens.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.blueGrey.shade50,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(cenario.resultadoSemMensagem),
                            )
                          else
                            for (final mensagem in mensagens)
                              Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade50,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      nomeEvento(texto(mensagem['tipo'])),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(texto(mensagem['mensagem'])),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Status: ${texto(mensagem['status'])} · '
                                      'Destinatário: +${texto(mensagem['telefone_destino'])}',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'SIMULAÇÃO — NÃO ENVIADA AO WHATSAPP',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text(
                      'Os dados são consultados diretamente na API do AceCourt. '
                      'A tela não cria, altera ou cancela reservas.',
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
