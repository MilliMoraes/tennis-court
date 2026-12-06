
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

  @override
  Widget build(BuildContext context) {
    final filtrados = registros.where((r) {
      return filtro == 'todos' ||
          r['tipo'] == filtro;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Logs e auditoria'),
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
