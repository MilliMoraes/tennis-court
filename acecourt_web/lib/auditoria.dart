
import 'package:flutter/material.dart';

class AuditoriaScreen extends StatefulWidget {
  final Future<dynamic> Function() consultar;

  const AuditoriaScreen({
    super.key,
    required this.consultar,
  });

  @override
  State<AuditoriaScreen> createState() =>
      _AuditoriaScreenState();
}

class _AuditoriaScreenState
    extends State<AuditoriaScreen> {
  List<Map<String, dynamic>> registros = [];
  bool carregando = true;
  String? erro;
  String filtro = 'todos';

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
            .map((e) => Map<String, dynamic>.from(e))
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

  String formatarTipo(String tipo) {
    switch (tipo) {
      case 'pagamento_aprovado':
        return 'Pagamento aprovado';
      case 'pagamento_recusado':
        return 'Pagamento recusado';
      case 'pagamento_expirado':
        return 'Pagamento expirado';
      default:
        return tipo.replaceAll('_', ' ');
    }
  }

  Color corEvento(String tipo) {
    if (tipo == 'pagamento_aprovado') {
      return Colors.green;
    }

    if (tipo == 'pagamento_recusado') {
      return Colors.red;
    }

    return Colors.orange;
  }

  String formatarData(dynamic valor) {
    final data = DateTime.tryParse(
      valor.toString(),
    );

    if (data == null) return valor.toString();

    final local = data.toLocal();

    String dois(int n) =>
        n.toString().padLeft(2, '0');

    return '${dois(local.day)}/${dois(local.month)}/${local.year}'
        ' às ${dois(local.hour)}:${dois(local.minute)}:${dois(local.second)}';
  }


  Widget _indicador(
    String titulo,
    int quantidade,
    IconData icone,
    Color cor,
    Color fundo,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: cor.withValues(alpha: 0.15),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icone,
            color: cor,
            size: 26,
          ),
          const SizedBox(height: 10),
          Text(
            quantidade.toString(),
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: cor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            titulo,
            style: TextStyle(
              fontSize: 13,
              color: cor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }



  @override
  Widget build(BuildContext context) {

    final total = registros.length;

    final aprovados = registros.where(
      (r) => r['tipo'] == 'pagamento_aprovado',
    ).length;

    final recusados = registros.where(
      (r) => r['tipo'] == 'pagamento_recusado',
    ).length;


    final filtrados = registros.where((r) {
      return filtro == 'todos' ||
          r['tipo'] == filtro;
    }).toList();

    return Scaffold(

          appBar: AppBar(
            backgroundColor: const Color(0xFF14513E),
            foregroundColor: Colors.white,
            title: const Text(
              'Logs e auditoria',
              style: TextStyle(
                fontWeight: FontWeight.w800,
              ),
            ),
            actions: [

          IconButton(
            onPressed: carregando ? null : carregar,
            icon: const Icon(Icons.refresh),
            tooltip: 'Atualizar registros',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Histórico de operações',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Acompanhe os eventos registrados '
              'nas reservas das suas quadras.',
            ),
            const SizedBox(height: 20),


      if (!carregando && erro == null) ...[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _indicador(
                'Total de eventos',
                total,
                Icons.history,
                const Color(0xFF14513E),
                const Color(0xFFE8EFEA),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _indicador(
                'Aprovados',
                aprovados,
                Icons.check_circle_outline,
                const Color(0xFF218344),
                const Color(0xFFE5F2E6),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _indicador(
                'Recusados',
                recusados,
                Icons.cancel_outlined,
                const Color(0xFFB93636),
                const Color(0xFFFBEAEA),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
      ],


            DropdownButtonFormField<String>(
              initialValue: filtro,
              decoration: const InputDecoration(
                labelText: 'Filtrar eventos',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'todos',
                  child: Text('Todos os eventos'),
                ),
                DropdownMenuItem(
                  value: 'pagamento_aprovado',
                  child: Text('Pagamentos aprovados'),
                ),
                DropdownMenuItem(
                  value: 'pagamento_recusado',
                  child: Text('Pagamentos recusados'),
                ),
              ],
              onChanged: (v) {
                if (v != null) {
                  setState(() => filtro = v);
                }
              },
            ),

            const SizedBox(height: 20),

            if (carregando)
              const LinearProgressIndicator()
            else if (erro != null)
              Text(
                erro!,
                style: const TextStyle(
                  color: Colors.red,
                ),
              )
            else ...[
              Text('${filtrados.length} registros'),
              const SizedBox(height: 10),
              Expanded(
                child: filtrados.isEmpty
                    ? const Center(
                        child: Text(
                          'Nenhum evento encontrado.',
                        ),
                      )
                    : ListView.builder(
                        itemCount: filtrados.length,
                        itemBuilder: (context, index) {
                          final r = filtrados[index];
                          final tipo =
                              r['tipo'].toString();

                          return Card(
                            child: ListTile(
                              leading: Icon(
                                Icons.history,
                                color: corEvento(tipo),
                              ),
                              title: Text(
                                formatarTipo(tipo),
                              ),
                              subtitle: Text(
                                'Reserva nº ${r['reserva_id']}\n'
                                'Quadra: ${r['quadra']}\n'
                                'Origem: ${r['origem']}\n'
                                '${formatarData(r['ocorrido_em'])}',
                              ),
                              isThreeLine: true,
                            ),
                          );
                        },
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
