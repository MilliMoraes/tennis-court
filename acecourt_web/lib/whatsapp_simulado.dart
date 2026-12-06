import 'package:flutter/material.dart';

class WhatsAppSimuladoScreen extends StatefulWidget {
  final Future<dynamic> Function() consultar;

  const WhatsAppSimuladoScreen({super.key, required this.consultar});

  @override
  State<WhatsAppSimuladoScreen> createState() => _WhatsAppSimuladoScreenState();
}

class _WhatsAppSimuladoScreenState extends State<WhatsAppSimuladoScreen> {
  List<Map<String, dynamic>> registros = [];
  bool carregando = true;
  String? erro;

  @override
  void initState() {
    super.initState();
    carregar();
  }

  Future<void> carregar() async {
    setState(() {
      carregando = true;
      erro = null;
    });

    try {
      final dados = await widget.consultar();

      if (!mounted) return;

      setState(() {
        registros = (dados as List)
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();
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

  String tipoMensagem(String tipo) {
    switch (tipo) {
      case 'reserva_confirmada':
        return 'Confirmação de reserva';
      case 'reserva_cancelada':
        return 'Aviso de cancelamento';
      default:
        return tipo.replaceAll('_', ' ');
    }
  }

  String dataHora(dynamic valor) {
    final data = DateTime.tryParse(valor.toString());
    if (data == null) return valor.toString();

    final local = data.toLocal();
    String dois(int n) => n.toString().padLeft(2, '0');

    return '${dois(local.day)}/${dois(local.month)}/${local.year}'
        ' às ${dois(local.hour)}:${dois(local.minute)}';
  }

  Widget mensagemCard(Map<String, dynamic> registro) {
    final tipo = registro['tipo']?.toString() ?? '';
    final telefone = registro['telefone_destino']?.toString() ?? '';
    final status = registro['status']?.toString() ?? 'simulada';

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.chat_bubble_outline, color: Color(0xff16845b)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tipoMensagem(tipo),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(
                  avatar: const Icon(Icons.science_outlined, size: 17),
                  label: Text(status.toUpperCase()),
                  backgroundColor: Colors.amber.shade100,
                ),
                const Chip(
                  label: Text('NÃO ENVIADA AO WHATSAPP'),
                  backgroundColor: Color(0xffeeeeee),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Reserva nº ${registro['reserva_id']} · ${registro['quadra'] ?? 'Quadra'}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text('Cliente: ${registro['nome_cliente'] ?? 'Não informado'}'),
            Text('Destinatário: +$telefone'),
            Text('Registrada em: ${dataHora(registro['criado_em'])}'),
            const Divider(height: 26),
            const Text(
              'Prévia da mensagem',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            SelectableText(
              registro['mensagem']?.toString() ?? '',
              style: const TextStyle(height: 1.45),
            ),
            const SizedBox(height: 12),
            const Text(
              'Registro demonstrativo: esta mensagem foi armazenada no AceCourt, '
              'mas não foi enviada a nenhum número.',
              style: TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('WhatsApp simulado'),
        actions: [
          IconButton(
            onPressed: carregando ? null : () => carregar(),
            icon: const Icon(Icons.refresh),
            tooltip: 'Atualizar mensagens',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Histórico de mensagens',
              style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Visualize as mensagens que o AceCourt prepararia para enviar '
              'após a confirmação ou o cancelamento de uma reserva.',
            ),
            const SizedBox(height: 12),
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, color: Colors.blueGrey),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Modo acadêmico: nenhuma conexão com a Meta é utilizada. '
                        'As mensagens são apenas registradas no banco de dados '
                        'para demonstrar o funcionamento da integração.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (carregando)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (erro != null)
              Expanded(
                child: Center(
                  child: Text(
                    erro!,
                    style: const TextStyle(color: Colors.red),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else if (registros.isEmpty)
              const Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.chat_bubble_outline,
                        size: 48,
                        color: Colors.black38,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Nenhuma mensagem simulada ainda.',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Marque o consentimento no agendamento e aprove um '
                        'pagamento ou cancele uma reserva para gerar uma mensagem.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              Text('${registros.length} mensagem(ns) registrada(s)'),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.separated(
                  itemCount: registros.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 12),
                  itemBuilder: (context, index) =>
                      mensagemCard(registros[index]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
