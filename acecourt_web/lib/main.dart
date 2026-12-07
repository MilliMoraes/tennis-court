import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'checkout.dart';
import 'auditoria.dart';
import 'notifications.dart';
import 'whatsapp_simulado.dart';
import 'testes_demonstracao.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

const brandName = 'Quadra Livre';
const green = Color(0xff336052);
const background = Color(0xfff7f8f6);
const ink = Color(0xff212b27);
const muted = Color(0xff53635c);
const line = Color(0xffdce4df);
const softGreen = Color(0xffeaf1ed);
const configuredApi = String.fromEnvironment('ACECOURT_API');
final base = apiBase();

String apiBase() {
  if (configuredApi.isNotEmpty) {
    return configuredApi.replaceFirst(RegExp(r'/+$'), '');
  }
  final host = Uri.base.host;
  return host.isEmpty || const {'localhost', '127.0.0.1', '::1'}.contains(host)
      ? 'http://127.0.0.1:8080'
      : '${Uri.base.origin}/api';
}

typedef Json = Map<String, dynamic>;
String txt(dynamic v) => v?.toString() ?? '';
List<Json> items(dynamic v) =>
    (v as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
String date(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime brTime(dynamic s) =>
    DateTime.parse(txt(s)).toUtc().subtract(const Duration(hours: 3));
String hh(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String period(Json h) => '${hh(brTime(h['inicio']))} – ${hh(brTime(h['fim']))}';
String brDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
String money(dynamic cents) =>
    'R\$ ${((num.tryParse(txt(cents)) ?? 0) / 100).toStringAsFixed(2).replaceAll('.', ',')}';
String coverage(Json q) => q['coberta'] == null
    ? 'Cobertura não informada'
    : q['coberta'] == true
    ? 'Coberta'
    : 'Descoberta';
DateTime today() => DateTime.now().toUtc().subtract(const Duration(hours: 3));
Future<dynamic> api(
  String method,
  String route, {
  Json? data,
  String? token,
}) async {
  final req = http.Request(method, Uri.parse('$base$route'));
  if (token != null) req.headers['Authorization'] = 'Bearer $token';
  if (data != null) {
    req.headers['Content-Type'] = 'application/json';
    req.body = jsonEncode(data);
  }
  final response = await http.Response.fromStream(
    await req.send().timeout(const Duration(seconds: 12)),
  ).timeout(const Duration(seconds: 12));
  final dynamic result = jsonDecode(utf8.decode(response.bodyBytes));
  if (response.statusCode >= 400)
    throw Exception(result is Map ? result['erro'] : 'Falha na comunicação.');
  return result;
}

void notify(BuildContext c, Object message) {
  ScaffoldMessenger.of(c).showSnackBar(
    SnackBar(content: Text(txt(message).replaceFirst('Exception: ', ''))),
  );
}

void open(BuildContext c, Widget w) =>
    Navigator.of(c).push(MaterialPageRoute(builder: (_) => w));

Future<void> enterDemo(BuildContext context) async {
  try {
    final session = Map<String, dynamic>.from(await api('POST', '/auth/demo'));
    if (!context.mounted) return;
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => Dashboard(session: session)));
  } catch (e) {
    if (context.mounted) notify(context, e);
  }
}

Widget field(
  TextEditingController c,
  String label, {
  bool secret = false,
  TextInputType? keyboard,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 14),
  child: TextField(
    controller: c,
    obscureText: secret,
    keyboardType: keyboard,
    decoration: InputDecoration(labelText: label),
  ),
);
Widget panel(Widget child) => Card(
  child: Padding(padding: const EdgeInsets.all(22), child: child),
);
Widget photo(Json q, {double height = 160}) => SizedBox(
  height: height,
  width: double.infinity,
  child: ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: q['temFoto'] == true && q['ativa'] != false
        ? Image.network(
            '$base/quadras/foto?id=${q['id']}',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => placeholder(),
          )
        : placeholder(),
  ),
);
Widget placeholder() => const ColoredBox(
  color: softGreen,
  child: Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.sports_tennis, size: 34, color: green),
        SizedBox(height: 8),
        Text('Foto não disponível', style: TextStyle(color: green)),
      ],
    ),
  ),
);
Widget header(String t, String subtitle) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(
      t,
      style: const TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w800,
        color: ink,
      ),
    ),
    const SizedBox(height: 7),
    Text(subtitle, style: const TextStyle(fontSize: 16, color: muted)),
    const SizedBox(height: 22),
  ],
);
Widget page(Widget child) => SafeArea(
  child: SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 28, 20, 40),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: SizedBox(width: double.infinity, child: child),
      ),
    ),
  ),
);
AppBar bar(String title, {ActivityInbox? inbox}) => AppBar(
  title: Text(title),
  actions: [
    Builder(
      builder: (context) =>
          NotificationBell(inbox ?? CustomerActivityScope.of(context).inbox),
    ),
  ],
);
void main() => runApp(const AceCourt());

class AceCourt extends StatefulWidget {
  const AceCourt({super.key});

  @override
  State<AceCourt> createState() => _AceCourtState();
}

class _AceCourtState extends State<AceCourt> {
  final activity = CustomerActivity();

  @override
  void dispose() {
    activity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: brandName,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: green).copyWith(
        primary: green,
        onPrimary: Colors.white,
        primaryContainer: softGreen,
        onPrimaryContainer: ink,
        secondaryContainer: softGreen,
        onSecondaryContainer: ink,
        surface: Colors.white,
        onSurface: ink,
        onSurfaceVariant: muted,
        outline: muted,
        outlineVariant: line,
      ),
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          color: ink,
          fontSize: 19,
          fontWeight: FontWeight.w800,
        ),
        shape: Border(bottom: BorderSide(color: line)),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        margin: EdgeInsets.zero,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: line),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: green,
          side: const BorderSide(color: line),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: green,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      fontFamily: 'Arial',
    ),
    builder: (_, child) =>
        CustomerActivityScope(activity: activity, child: child!),
    home: const Home(),
  );
}

class Home extends StatelessWidget {
  const Home({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: bar(brandName),
    body: page(
      LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 760;
          final introduction = Padding(
            padding: EdgeInsets.all(wide ? 40 : 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reserve sua\nquadra de tênis.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: wide ? 54 : 34,
                    fontWeight: FontWeight.w900,
                    letterSpacing: wide ? -2.4 : -1.2,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Escolha uma quadra e confira os horários livres.',
                  style: TextStyle(
                    color: Color(0xffd8e5de),
                    fontSize: 16,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xffd7f68e),
                    foregroundColor: const Color(0xff172c26),
                  ),
                  onPressed: () => open(context, const Catalog()),
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('Encontrar quadras'),
                ),
              ],
            ),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: ColoredBox(
                  color: const Color(0xff172c26),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Image.asset(
                          'assets/images/banner_home.jpg',
                          fit: BoxFit.cover,
                          alignment: wide
                              ? Alignment.centerRight
                              : Alignment.center,
                          excludeFromSemantics: true,
                        ),
                      ),
                      const Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xf0122720), Color(0x77122720)],
                            ),
                          ),
                        ),
                      ),
                      ConstrainedBox(
                        constraints: BoxConstraints(minHeight: wide ? 328 : 0),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 620),
                            child: introduction,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = wide
                      ? (constraints.maxWidth - 16) / 2
                      : constraints.maxWidth;
                  return Wrap(
                    spacing: 16,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: width,
                        child: _HomeAccess(
                          title: 'Já tem uma reserva?',
                          description: 'Acesse com seu telefone e código.',
                          icon: Icons.confirmation_number_outlined,
                          label: 'Consultar reserva',
                          onPressed: () => open(context, const Lookup()),
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: Builder(
                          builder: (context) {
                            final activity = CustomerActivityScope.of(context);
                            final customer = activity.name;
                            return _HomeAccess(
                              title: customer == null
                                  ? 'Área do cliente'
                                  : 'Olá, $customer',
                              description: 'Acompanhe as notificações das suas reservas.',
                              icon: Icons.person_outline,
                              label: customer == null
                                  ? 'Entrar como cliente'
                                  : 'Sair da conta',
                              onPressed: customer == null
                                  ? () => open(
                                      context,
                                      const AccountLogin(customer: true),
                                    )
                                  : activity.signOut,
                            );
                          },
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: _HomeAccess(
                          title: 'Área do proprietário',
                          description: 'Gerencie quadras, horários e reservas.',
                          icon: Icons.calendar_month_outlined,
                          label: 'Entrar ou criar conta',
                          onPressed: () => open(context, const AccountLogin()),
                          secondaryLabel: 'Acessar demonstração sem senha',
                          onSecondaryPressed: () => enterDemo(context),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _HomeAccess extends StatelessWidget {
  const _HomeAccess({
    required this.title,
    required this.description,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.secondaryLabel,
    this.onSecondaryPressed,
  });

  final String title;
  final String description;
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final String? secondaryLabel;
  final VoidCallback? onSecondaryPressed;

  @override
  Widget build(BuildContext context) => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: ink,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(description, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: onPressed,
          icon: Icon(icon),
          label: Text(label),
        ),
        if (secondaryLabel != null && onSecondaryPressed != null) ...[
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: onSecondaryPressed,
            icon: const Icon(Icons.play_circle_outline),
            label: Text(secondaryLabel!),
          ),
        ],
      ],
    ),
  );
}

class Catalog extends StatefulWidget {
  const Catalog({super.key});
  @override
  State<Catalog> createState() => _CatalogState();
}

class _CatalogState extends State<Catalog> {
  List<Json> courts = [];
  bool loading = true;
  String? error;
  String search = '';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final list = items(await api('GET', '/quadras'));
      if (mounted) setState(() => courts = list);
    } catch (e) {
      if (mounted) setState(() => error = txt(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final filtered = courts
        .where(
          (q) => ('${q['nome']} ${q['piso']}').toLowerCase().contains(
            search.trim().toLowerCase(),
          ),
        )
        .toList();
    return Scaffold(
      appBar: bar('Quadras disponíveis'),
      body: page(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header(
              'Encontre sua quadra',
              'Escolha o espaço ideal para a sua partida.',
            ),
            TextField(
              onChanged: (value) => setState(() => search = value),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Buscar nome ou tipo de piso',
              ),
            ),
            const SizedBox(height: 16),
            if (loading)
              const Center(child: CircularProgressIndicator())
            else if (error != null)
              Column(
                children: [
                  Text(error!),
                  TextButton(
                    onPressed: load,
                    child: const Text('Tentar novamente'),
                  ),
                ],
              )
            else if (filtered.isEmpty)
              const Text('Nenhuma quadra encontrada.')
            else
              LayoutBuilder(
                builder: (c, box) {
                  final n = box.maxWidth > 850
                      ? 3
                      : box.maxWidth > 550
                      ? 2
                      : 1;
                  final w = (box.maxWidth - (n - 1) * 16) / n;
                  return Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: filtered
                        .map(
                          (q) => SizedBox(
                            width: w,
                            child: panel(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  photo(q),
                                  const SizedBox(height: 14),
                                  Text(
                                    txt(q['nome']),
                                    style: const TextStyle(
                                      fontSize: 21,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text('${q['piso']} · ${coverage(q)}'),
                                  Text(
                                    q['temIluminacao'] == true
                                        ? 'Com iluminação'
                                        : 'Sem iluminação',
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    '${money(q['valorHoraCentavos'])}/h',
                                    style: const TextStyle(
                                      fontSize: 23,
                                      fontWeight: FontWeight.bold,
                                      color: green,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  FilledButton(
                                    onPressed: () => open(c, Booking(q: q)),
                                    child: const Text(
                                      'Ver horários e reservar',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class Booking extends StatefulWidget {
  final Json q;
  const Booking({super.key, required this.q});
  @override
  State<Booking> createState() => _BookingState();
}

class _BookingState extends State<Booking> {
  DateTime selectedDate = today();
  List<Json> slots = [];
  String? selected;
  bool loading = true, busy = false, consent = false, sending = false;
  String? error;
  int revision = 0;
  Timer? timer;
  final name = TextEditingController(), phone = TextEditingController();
  @override
  void initState() {
    super.initState();
    name.text = CustomerActivityScope.read(context).name ?? '';
    load();
    timer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => load(silent: true),
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    name.dispose();
    phone.dispose();
    super.dispose();
  }

  Future<void> load({bool silent = false}) async {
    if (busy && silent) return;
    final seq = ++revision;
    final d = date(selectedDate);
    busy = true;
    if (!silent && mounted)
      setState(() {
        loading = true;
        error = null;
        slots = [];
        selected = null;
      });
    try {
      final list = items(
        await api('GET', '/horarios?quadraId=${widget.q['id']}&data=$d'),
      );
      if (!mounted || seq != revision) return;
      setState(() {
        slots = list;
        error = null;
        loading = false;
        if (!list.any((e) => txt(e['id']) == selected)) selected = null;
      });
    } catch (e) {
      if (mounted && seq == revision)
        setState(() {
          error = txt(e);
          loading = false;
          slots = [];
          selected = null;
        });
    } finally {
      if (seq == revision) busy = false;
    }
  }

  Future<void> chooseDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: today().subtract(const Duration(days: 1)),
      lastDate: today().add(const Duration(days: 365)),
    );
    if (d != null && mounted) {
      setState(() => selectedDate = d);
      await load();
    }
  }

  Future<void> reserve() async {
    if (selected == null || sending) return;
    if (name.text.trim().split(RegExp(r'\s+')).length < 2 ||
        phone.text.trim().isEmpty) {
      notify(context, 'Informe nome completo e telefone.');
      return;
    }
    final inbox = CustomerActivityScope.read(context).inbox;
    setState(() => sending = true);
    try {
      final r = Map<String, dynamic>.from(
        await api(
          'POST',
          '/reservas',
          data: {
            'horarioId': selected,
            'nomeCliente': name.text,
            'telefone': phone.text,
            'whatsapp': consent,
          },
        ),
      );
      if (!mounted) return;
      inbox.add('requested-${r['id']}', 'Reserva nº ${r['id']} solicitada.');
      await load();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Solicitação registrada'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'A reserva está PENDENTE. A confirmação depende do pagamento.',
                ),
                const SizedBox(height: 12),
                Text('Reserva nº ${r['id']}'),
                const SizedBox(height: 10),
                const Text('Guarde seu código individual:'),
                SelectableText(txt(r['codigoAcesso'])),
                TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: txt(r['codigoAcesso'])),
                    );
                    if (c.mounted) notify(c, 'Código copiado.');
                  },
                  icon: const Icon(Icons.copy),
                  label: const Text('Copiar código'),
                ),
                const Text(
                  'Prossiga para o pagamento para confirmar sua reserva.',
                ),
              ],
            ),
          ),

          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Fechar'),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.payment),
              label: const Text('Ir para pagamento'),
              onPressed: () async {
                final telefone = phone.text.trim();
                Navigator.pop(c);

                if (!mounted) return;

                await showDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => CheckoutScreen(
                    reservaId: txt(r['id']),
                    valorCentavos: int.tryParse(
                      txt(widget.q['valorHoraCentavos']),
                    ),
                    processar: (metodo, aprovar) async {
                      final payment = await api(
                        'POST',
                        '/pagamentos',
                        data: {
                          'reservaId': r['id'],
                          'telefone': telefone,
                          'codigo': r['codigoAcesso'],
                          'metodo': metodo,
                          'simularAprovacao': aprovar,
                        },
                      );
                      if (mounted && payment['status'] == 'aprovado') {
                        inbox.add(
                          'confirmed-${r['id']}',
                          'Reserva nº ${r['id']} confirmada.',
                        );
                      }
                      return payment;
                    },
                  ),
                );

                if (mounted) {
                  await load();
                }
              },
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) notify(context, e);
      await load(silent: true);
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: bar('Detalhes da quadra'),
    body: page(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header(
            txt(widget.q['nome']),
            '${widget.q['piso']} · ${coverage(widget.q)} · ${money(widget.q['valorHoraCentavos'])}/h',
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 760;
              final details = photo(widget.q, height: wide ? 300 : 220);
              final form = panel(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Escolha o horário',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: chooseDate,
                      icon: const Icon(Icons.calendar_month),
                      label: Text(brDate(selectedDate)),
                    ),
                    const SizedBox(height: 14),
                    if (loading)
                      const Center(child: CircularProgressIndicator())
                    else if (error != null)
                      Text(error!)
                    else if (slots.isEmpty)
                      const Text('Não existem horários livres nesta data.')
                    else
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: slots
                            .map(
                              (h) => ChoiceChip(
                                label: Text(period(h)),
                                selected: selected == txt(h['id']),
                                onSelected: (_) =>
                                    setState(() => selected = txt(h['id'])),
                              ),
                            )
                            .toList(),
                      ),
                    const SizedBox(height: 20),
                    const Text(
                      'Seus dados',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    field(name, 'Nome completo'),
                    field(
                      phone,
                      'Telefone com DDD',
                      keyboard: TextInputType.phone,
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: consent,
                      onChanged: (v) => setState(() => consent = v ?? false),
                      title: const Text(
                        'Aceito receber confirmações e avisos de cancelamento por WhatsApp (simulação acadêmica).',
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: selected == null || sending ? null : reserve,
                      child: Text(
                        sending
                            ? 'Registrando...'
                            : 'Reservar e aguardar pagamento',
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Reserva de 1 hora. Limite de 2 por dia. Horários de Brasília.',
                      style: TextStyle(color: muted),
                    ),
                  ],
                ),
              );
              if (!wide) {
                return Column(
                  children: [details, const SizedBox(height: 16), form],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: details),
                  const SizedBox(width: 20),
                  Expanded(flex: 3, child: form),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );
}

String reservationStatus(Object? status) => switch (status) {
  'pendente' => 'Aguardando pagamento',
  'confirmada' => 'Confirmada',
  'cancelada' => 'Cancelada',
  'expirada' => 'Expirada',
  'concluida' => 'Concluída',
  _ => txt(status),
};

Future<String?> confirmCancellation(
  BuildContext context,
  Json reservation, {
  required bool reasonRequired,
}) {
  final form = GlobalKey<FormState>();
  var reason = '';
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Cancelar reserva?'),
      content: Form(
        key: form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${reservation['quadra']} · ${brDate(brTime(reservation['inicio']))} · ${period(reservation)}',
              ),
              const SizedBox(height: 8),
              const Text('O horário será liberado para outra reserva.'),
              const SizedBox(height: 8),
              Text(
                reservation['status'] == 'confirmada'
                    ? 'Ao confirmar o cancelamento, o valor pago pela reserva não será reembolsado.'
                    : 'Em caso de cancelamento, eventuais valores pagos pela reserva não serão reembolsados.',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              TextFormField(
                maxLength: 500,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: reasonRequired ? 'Motivo' : 'Motivo (opcional)',
                ),
                onChanged: (value) => reason = value.trim(),
                validator: (_) => reasonRequired && reason.isEmpty
                    ? 'Informe o motivo do cancelamento.'
                    : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Manter reserva'),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) {
              Navigator.pop(dialogContext, reason);
            }
          },
          child: const Text('Confirmar cancelamento'),
        ),
      ],
    ),
  );
}

class Lookup extends StatefulWidget {
  const Lookup({super.key});
  @override
  State<Lookup> createState() => _LookupState();
}

class _LookupState extends State<Lookup> {
  final phone = TextEditingController(), code = TextEditingController();
  Json? result;
  Json? lookupCredentials;
  bool busy = false;
  @override
  void dispose() {
    phone.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> query() async {
    final credentials = {'telefone': phone.text, 'codigo': code.text.trim()};
    setState(() => busy = true);
    try {
      final r = Map<String, dynamic>.from(
        await api('POST', '/reservas/consulta', data: credentials),
      );
      if (mounted)
        setState(() {
          result = r;
          lookupCredentials = credentials;
        });
    } catch (e) {
      if (mounted) {
        setState(() => result = null);
        notify(context, e);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> cancel() async {
    final reservation = result;
    final credentials = lookupCredentials;
    if (busy || reservation == null || credentials == null) return;
    final reason = await confirmCancellation(
      context,
      reservation,
      reasonRequired: false,
    );
    if (reason == null || !mounted) return;
    setState(() => busy = true);
    try {
      final cancelled = await api(
        'POST',
        '/reservas/cancelar',
        data: {
          ...credentials,
          'reservaId': reservation['id'],
          if (reason.isNotEmpty) 'motivo': reason,
        },
      );
      if (!mounted) return;
      setState(
        () =>
            result = {...reservation, ...Map<String, dynamic>.from(cancelled)},
      );
      notify(context, 'Reserva cancelada.');
      CustomerActivityScope.read(context).inbox.add(
        'cancelled-${reservation['id']}',
        'Reserva nº ${reservation['id']} cancelada.',
      );
    } catch (e) {
      if (mounted) notify(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: bar('Minha reserva'),
    body: page(
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header('Consultar reserva', 'Não é necessário fazer login.'),
              field(phone, 'Telefone com DDD', keyboard: TextInputType.phone),
              field(code, 'Código individual de acesso'),
              FilledButton(
                onPressed: busy ? null : query,
                child: const Text('Consultar'),
              ),
              if (result != null) ...[
                const Divider(height: 36),
                Text(
                  txt(result!['quadra']),
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${brDate(brTime(result!['inicio']))} · ${period(result!)}',
                ),
                Text('Status: ${reservationStatus(result!['status'])}'),
                Text(
                  'WhatsApp (simulação): ${result!['status_envio'] ?? 'não solicitado'}',
                ),
                if (result!['pode_cancelar'] == true) ...[
                  const SizedBox(height: 15),
                  OutlinedButton(
                    onPressed: busy ? null : cancel,
                    child: const Text('Cancelar reserva'),
                  ),
                ] else if (result!['status'] == 'confirmada' &&
                    result!['prazo_cancelamento'] != null) ...[
                  const SizedBox(height: 15),
                  Text(
                    'O prazo para cancelamento pelo app terminou em '
                    '${brDate(brTime(result!['prazo_cancelamento']))} às '
                    '${hh(brTime(result!['prazo_cancelamento']))} (Brasília).',
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

class AccountLogin extends StatefulWidget {
  const AccountLogin({super.key, this.customer = false});
  final bool customer;
  @override
  State<AccountLogin> createState() => _AccountLoginState();
}

class _AccountLoginState extends State<AccountLogin> {
  bool signup = false, busy = false;
  final name = TextEditingController(),
      email = TextEditingController(),
      pw = TextEditingController();
  @override
  void dispose() {
    name.dispose();
    email.dispose();
    pw.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() => busy = true);
    try {
      final r = Map<String, dynamic>.from(
        await api(
          'POST',
          '/${widget.customer ? 'cliente' : 'auth'}/${signup ? 'cadastro' : 'login'}',
          data: {'nome': name.text, 'email': email.text, 'senha': pw.text},
        ),
      );
      if (mounted) {
        pw.clear();
        if (widget.customer) {
          CustomerActivityScope.read(context)
              .signIn(txt(r['id']), txt(r['nome']));
          Navigator.pop(context);
          return;
        }
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => Dashboard(session: r)),
        );
      }
    } catch (e) {
      if (mounted) notify(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: bar(widget.customer ? 'Área do cliente' : 'Área do proprietário'),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SizedBox(
              width: double.infinity,
              child: Card(
                margin: EdgeInsets.zero,
                elevation: 0,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: const BorderSide(color: line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      color: softGreen,
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.sports_tennis,
                            color: green,
                            size: 32,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            signup ? 'Crie sua conta' : 'Bem-vindo de volta',
                            style: const TextStyle(
                              color: ink,
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.customer
                                ? 'Acompanhe as notificações das suas reservas.'
                                : signup
                                ? 'Cadastre-se para gerenciar suas quadras.'
                                : 'Entre para administrar suas quadras.',
                            style: const TextStyle(color: ink, fontSize: 16),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (signup)
                            field(
                              name,
                              widget.customer
                                  ? 'Nome completo'
                                  : 'Nome completo ou estabelecimento',
                            ),
                          field(
                            email,
                            'E-mail',
                            keyboard: TextInputType.emailAddress,
                          ),
                          field(pw, 'Senha', secret: true),
                          FilledButton(
                            onPressed: busy ? null : submit,
                            child: Text(
                              busy
                                  ? 'Aguarde...'
                                  : signup
                                  ? 'Criar conta'
                                  : 'Entrar',
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => setState(() => signup = !signup),
                            child: Text(
                              signup ? 'Já tenho conta' : 'Criar uma conta',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class Dashboard extends StatefulWidget {
  final Json session;
  const Dashboard({super.key, required this.session});
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  final inbox = ActivityInbox();
  String get token => txt(widget.session['token']);
  List<Json> courts = [], reservations = [], agenda = [];
  String? courtId;
  DateTime day = today();
  int tab = 0, seq = 0;
  int? hour = 8;
  bool busy = false, polling = false, cancelling = false;
  bool loadingRegistrations = false;
  String? error;
  Timer? timer;
  Set<String>? knownConfirmed;
  int notices = 0;
  @override
  void initState() {
    super.initState();
    inbox.add('welcome', 'Boas-vindas!');
    refresh();
    unawaited(loadRegistrationNotifications());
    timer = Timer.periodic(const Duration(seconds: 2), (_) {
      unawaited(poll());
      unawaited(loadRegistrationNotifications());
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    inbox.dispose();
    super.dispose();
  }

  Future<void> loadRegistrationNotifications() async {
    if (loadingRegistrations) return;
    loadingRegistrations = true;
    try {
      final registrations = await api(
        'GET',
        '/proprietario/notificacoes/cadastros',
        token: token,
      ) as List;
      if (!mounted) return;
      for (final id in registrations.reversed) {
        inbox.add('customer-$id', 'Novo cliente cadastrado.');
      }
    } catch (_) {
      // A próxima consulta tenta novamente sem interromper a agenda.
    } finally {
      loadingRegistrations = false;
    }
  }

  Future<void> poll() async {
    if (polling || busy) return;
    polling = true;
    try {
      final list = items(
        await api('GET', '/proprietario/reservas', token: token),
      );
      if (!mounted) return;
      final now = list
          .where((r) => r['status'] == 'confirmada')
          .map((r) => txt(r['id']))
          .toSet();
      final n = knownConfirmed == null
          ? 0
          : now.difference(knownConfirmed!).length;
      setState(() {
        reservations = list;
        knownConfirmed = now;
        notices += n;
      });
      final recentBookings = list
          .where(
            (r) => r['status'] == 'pendente' || r['status'] == 'confirmada',
          )
          .take(50)
          .toList();
      for (final booking in recentBookings.reversed) {
        inbox.add(
          'booked-${booking['id']}',
          'Reserva realizada na sua quadra ${booking['quadra']} por ${booking['nome_cliente']}.',
        );
      }
      if (n > 0) notify(context, 'Nova reserva confirmada!');
      if (tab == 1) await loadAgenda();
    } catch (e) {
      if (mounted) setState(() => error = txt(e));
    } finally {
      polling = false;
    }
  }

  Future<void> refresh() async {
    setState(() => busy = true);
    try {
      final list = items(
        await api('GET', '/proprietario/quadras', token: token),
      );
      if (!mounted) return;
      setState(() {
        courts = list;
        error = null;
        if (!list.any((q) => txt(q['id']) == courtId))
          courtId = list.isEmpty ? null : txt(list.first['id']);
      });
      await loadAgenda();
    } catch (e) {
      if (mounted) setState(() => error = txt(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
    await poll();
  }

  Future<void> loadAgenda() async {
    final id = courtId;
    final d = date(day);
    final n = ++seq;
    if (id == null) {
      if (mounted) setState(() => agenda = []);
      return;
    }
    try {
      final list = items(
        await api(
          'GET',
          '/proprietario/agenda?quadraId=$id&data=$d',
          token: token,
        ),
      );
      if (mounted && n == seq) setState(() => agenda = list);
    } catch (e) {
      if (mounted && n == seq) setState(() => error = txt(e));
    }
  }

  Future<void> edit([Json? q]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => CourtForm(token: token, q: q),
    );
    if (saved == true && mounted) await refresh();
  }

  Future<void> addHour() async {
    if (courtId == null || hour == null) return;
    try {
      await api(
        'POST',
        '/horarios',
        token: token,
        data: {
          'quadraId': courtId,
          'inicio':
              '${date(day)}T${hour.toString().padLeft(2, '0')}:00:00-03:00',
        },
      );
      if (mounted) notify(context, 'Horário cadastrado.');
      await loadAgenda();
    } catch (e) {
      if (mounted) notify(context, e);
    }
  }

  Future<void> toggle(Json h, bool v) async {
    try {
      await api(
        'PUT',
        '/horarios',
        token: token,
        data: {'id': h['id'].toString(), 'disponibilizado': v},
      );
      await loadAgenda();
    } catch (e) {
      if (mounted) notify(context, e);
    }
  }

  Future<void> cancelReservation(Json reservation) async {
    if (cancelling) return;
    final reason = await confirmCancellation(
      context,
      reservation,
      reasonRequired: true,
    );
    if (reason == null || !mounted) return;
    setState(() => cancelling = true);
    try {
      final id = txt(reservation['id']);
      final cancelled = Map<String, dynamic>.from(
        await api(
          'POST',
          '/proprietario/reservas/$id/cancelar',
          token: token,
          data: {'motivo': reason},
        ),
      );
      if (!mounted) return;
      setState(() {
        reservations = [
          for (final current in reservations)
            if (txt(current['id']) == id)
              {...current, ...cancelled}
            else
              current,
        ];
      });
      notify(context, 'Reserva cancelada.');
      inbox.add('cancelled-$id', 'Reserva nº $id cancelada.');
      if (tab == 1) await loadAgenda();
    } catch (e) {
      if (mounted) notify(context, e);
    } finally {
      if (mounted) setState(() => cancelling = false);
    }
  }

  Future<void> pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: today().subtract(const Duration(days: 30)),
      lastDate: today().add(const Duration(days: 365)),
    );
    if (d != null && mounted) {
      setState(() => day = d);
      await loadAgenda();
    }
  }

  void selectSection(int index) {
    setState(() => tab = index);
    if (index == 1) loadAgenda();
    if (index == 2) poll();
  }

  Future<void> signOut() async {
    try {
      await api('POST', '/auth/sair', token: token);
    } catch (_) {}
    if (mounted) Navigator.pop(context);
  }

  Widget menuItem({
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
    bool? selected,
    bool compact = false,
  }) {
    final title = Text(
      label,
      textAlign: compact ? TextAlign.center : TextAlign.start,
    );
    return Semantics(
      selected: selected,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: selected == true ? softGreen : null,
          foregroundColor: selected == true ? green : ink,
          textStyle: TextStyle(
            fontWeight: selected == true ? FontWeight.w700 : FontWeight.w600,
          ),
          alignment: compact ? Alignment.center : Alignment.centerLeft,
          minimumSize: Size(0, compact ? 70 : 44),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: compact
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 20),
                  const SizedBox(height: 4),
                  title,
                ],
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 20),
                  const SizedBox(width: 10),
                  Flexible(child: title),
                ],
              ),
      ),
    );
  }

  Widget navigationMenu({required bool compact}) {
    final sections = [
      for (final (index, label, icon) in const [
        (0, 'Minhas quadras', Icons.sports_tennis),
        (1, 'Agenda', Icons.calendar_month_outlined),
        (2, 'Reservas', Icons.confirmation_number_outlined),
      ])
        menuItem(
          label: label,
          icon: icon,
          selected: tab == index,
          compact: compact,
          onPressed: () => selectSection(index),
        ),
    ];
    final shortcuts = [
      menuItem(
        label: 'Relatórios',
        icon: Icons.receipt_long_outlined,
        onPressed: () =>
            open(context, RentalReport(token: token, inbox: inbox)),
      ),
      menuItem(
        label: 'Auditoria',
        icon: Icons.history,
        onPressed: () => open(
          context,
          AuditoriaScreen(
            consultar: () =>
                api('GET', '/proprietario/auditoria', token: token),
          ),
        ),
      ),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (compact)
              Row(
                children: [for (final item in sections) Expanded(child: item)],
              )
            else
              ...sections,
            const Divider(height: 16, indent: 8, endIndent: 8),
            if (compact)
              Row(
                children: [for (final item in shortcuts) Expanded(child: item)],
              )
            else
              ...shortcuts,
          ],
        ),
      ),
    );
  }

  Widget toolsMenu({required bool compact}) => MenuAnchor(
    menuChildren: [
      MenuItemButton(
        leadingIcon: const Icon(Icons.chat_bubble_outline),
        onPressed: () => open(
          context,
          WhatsAppSimuladoScreen(
            consultar: () =>
                api('GET', '/proprietario/notificacoes', token: token),
          ),
        ),
        child: const Text('WhatsApp simulado'),
      ),
      MenuItemButton(
        leadingIcon: const Icon(Icons.science_outlined),
        onPressed: () => open(
          context,
          TestesDemonstracaoScreen(
            consultar: (rota) => api('GET', rota, token: token),
          ),
        ),
        child: const Text('Testes demonstrativos'),
      ),
    ],
    builder: (context, controller, child) {
      void toggleMenu() {
        if (controller.isOpen) {
          controller.close();
        } else {
          controller.open();
        }
      }

      return compact
          ? IconButton(
              tooltip: 'Ferramentas',
              onPressed: toggleMenu,
              icon: const Icon(Icons.more_vert),
            )
          : TextButton.icon(
              onPressed: toggleMenu,
              icon: const Icon(Icons.expand_more),
              label: const Text('Ferramentas'),
            );
    },
  );

  Widget dashboardContent() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (error != null)
        Text(error!, style: const TextStyle(color: Colors.red)),
      if (busy) const LinearProgressIndicator(),
      if (tab == 0)
        panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                onPressed: busy ? null : () => edit(),
                icon: const Icon(Icons.add),
                label: const Text('Cadastrar quadra'),
              ),
              const SizedBox(height: 12),
              if (courts.isEmpty) const Text('Nenhuma quadra cadastrada.'),
              for (final q in courts)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.sports_tennis, color: green),
                  title: Text(txt(q['nome'])),
                  subtitle: Text(
                    '${coverage(q)} · ${money(q['valorHoraCentavos'])}/h · ${q['ativa'] == true ? 'Ativa' : 'Inativa'}',
                  ),
                  trailing: IconButton(
                    onPressed: () => edit(q),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                ),
            ],
          ),
        ),
      if (tab == 1)
        panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (courts.isEmpty)
                const Text('Cadastre uma quadra primeiro.')
              else ...[
                DropdownButton<String>(
                  isExpanded: true,
                  value: courtId,
                  items: courts
                      .map(
                        (q) => DropdownMenuItem(
                          value: txt(q['id']),
                          child: Text(txt(q['nome'])),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    setState(() => courtId = v);
                    loadAgenda();
                  },
                ),
                OutlinedButton.icon(
                  onPressed: pickDate,
                  icon: const Icon(Icons.calendar_month),
                  label: Text(brDate(day)),
                ),
                const SizedBox(height: 8),
                DropdownButton<int>(
                  value: hour,
                  items: List.generate(
                    24,
                    (i) => DropdownMenuItem(
                      value: i,
                      child: Text('${i.toString().padLeft(2, '0')}:00'),
                    ),
                  ),
                  onChanged: (v) => setState(() => hour = v),
                ),
                FilledButton.icon(
                  onPressed: addHour,
                  icon: const Icon(Icons.add),
                  label: const Text('Disponibilizar uma hora'),
                ),
                const Divider(height: 28),
                if (agenda.isEmpty)
                  const Text('Nenhum horário cadastrado para esta data.'),
                for (final h in agenda)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(period(h)),
                    subtitle: Text(
                      h['reserva_id'] != null
                          ? '${h['nome_cliente']} · ${h['status']}'
                          : h['disponibilizado'] == true
                          ? 'Disponível'
                          : 'Bloqueado',
                    ),
                    trailing: Switch(
                      value: h['disponibilizado'] == true,
                      onChanged: h['reserva_id'] != null
                          ? null
                          : (v) => toggle(h, v),
                    ),
                  ),
              ],
            ],
          ),
        ),
      if (tab == 2)
        panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Agendamentos recebidos',
                style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              if (reservations.isEmpty)
                const Text('Nenhuma reserva registrada.'),
              for (final r in reservations)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${r['nome_cliente']} · ${reservationStatus(r['status'])}',
                  ),
                  trailing: r['pode_cancelar'] == true
                      ? IconButton(
                          tooltip: 'Cancelar reserva',
                          onPressed: cancelling
                              ? null
                              : () => cancelReservation(r),
                          icon: const Icon(Icons.event_busy_outlined),
                        )
                      : null,
                  subtitle: Text(
                    '${r['quadra']} · ${brDate(brTime(r['inicio']))} ${period(r)}\nContato: ${r['telefone_normalizado']}',
                  ),
                ),
            ],
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 560;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Painel do proprietário'),
        actions: [
          NotificationBell(inbox),
          toolsMenu(compact: compact),
          if (compact)
            IconButton(
              tooltip: 'Sair',
              onPressed: signOut,
              icon: const Icon(Icons.logout),
            )
          else
            TextButton.icon(
              onPressed: signOut,
              icon: const Icon(Icons.logout),
              label: const Text('Sair'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: page(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: softGreen,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Olá, ${widget.session['nome']}',
                    style: const TextStyle(
                      color: ink,
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Administre suas quadras e acompanhe a ocupação.',
                    style: TextStyle(color: muted, fontSize: 16),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      Chip(
                        avatar: const Icon(Icons.sports_tennis),
                        label: Text('${courts.length} quadras'),
                      ),
                      Chip(
                        avatar: const Icon(Icons.event_available_outlined),
                        label: Text(
                          '${reservations.where((r) => r['status'] == 'confirmada').length} confirmadas',
                        ),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.notifications_outlined),
                        label: Text('$notices novos avisos'),
                        onPressed: () => setState(() {
                          tab = 2;
                          notices = 0;
                        }),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 800) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      navigationMenu(compact: true),
                      const SizedBox(height: 16),
                      dashboardContent(),
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 208, child: navigationMenu(compact: false)),
                    const SizedBox(width: 20),
                    Expanded(child: dashboardContent()),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class RentalReport extends StatefulWidget {
  const RentalReport({super.key, required this.token, required this.inbox});
  final ActivityInbox inbox;

  final String token;

  @override
  State<RentalReport> createState() => _RentalReportState();
}

class _RentalReportState extends State<RentalReport> {
  late DateTimeRange range;
  List<Json>? rentals;
  String? error;
  bool loading = false;

  @override
  void initState() {
    super.initState();
    final current = today();
    range = DateTimeRange(
      start: DateTime(current.year, current.month),
      end: DateTime(current.year, current.month, current.day),
    );
  }

  Future<void> selectPeriod() async {
    final selected = await showDateRangePicker(
      context: context,
      initialDateRange: range,
      firstDate: DateTime(1900),
      lastDate: DateUtils.dateOnly(today()),
      helpText: 'Selecionar período',
      saveText: 'Aplicar',
      cancelText: 'Voltar',
      fieldStartLabelText: 'Data inicial',
      fieldEndLabelText: 'Data final',
    );
    if (selected == null || !mounted) return;
    setState(() {
      range = selected;
      rentals = null;
      error = null;
    });
  }

  Future<void> generate() async {
    setState(() {
      loading = true;
      rentals = null;
      error = null;
    });
    try {
      final query = Uri(
        queryParameters: {'inicio': date(range.start), 'fim': date(range.end)},
      ).query;
      final list = items(
        await api(
          'GET',
          '/proprietario/relatorios/locacoes?$query',
          token: widget.token,
        ),
      );
      if (mounted) setState(() => rentals = list);
    } catch (e) {
      if (mounted) {
        setState(() => error = txt(e).replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: bar('Relatórios', inbox: widget.inbox),
    body: page(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header(
            'Locações realizadas',
            'Consulte as locações e os clientes de cada período.',
          ),
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Período', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    OutlinedButton.icon(
                      onPressed: loading ? null : selectPeriod,
                      icon: const Icon(Icons.date_range_outlined),
                      label: Text(
                        '${brDate(range.start)} – ${brDate(range.end)}',
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: loading ? null : generate,
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: const Text('Gerar relatório'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (loading) const LinearProgressIndicator(),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (rentals case final list?)
            panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    list.length == 1 ? '1 locação' : '${list.length} locações',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  if (list.isEmpty)
                    const Text('Nenhuma locação realizada nesse período.'),
                  for (final rental in list)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.person_outline),
                      title: Text(txt(rental['nome_cliente'])),
                      subtitle: Text(
                        '${rental['telefone_normalizado']}\n'
                        '${rental['quadra']} · ${brDate(brTime(rental['inicio']))} · ${period(rental)}',
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

class CourtForm extends StatefulWidget {
  final String token;
  final Json? q;
  const CourtForm({super.key, required this.token, this.q});
  @override
  State<CourtForm> createState() => _CourtFormState();
}

class _CourtFormState extends State<CourtForm> {
  late TextEditingController name, piso, price;
  String coverageValue = 'unknown';
  bool light = false, active = true, remove = false, busy = false;
  Uint8List? image;
  @override
  void initState() {
    super.initState();
    final q = widget.q ?? {};
    name = TextEditingController(text: txt(q['nome']));
    piso = TextEditingController(text: txt(q['piso']));
    price = TextEditingController(
      text: q['valorHoraCentavos'] == null
          ? ''
          : ((q['valorHoraCentavos'] as num) / 100)
                .toStringAsFixed(2)
                .replaceAll('.', ','),
    );
    coverageValue = q['coberta'] == null
        ? 'unknown'
        : q['coberta'] == true
        ? 'yes'
        : 'no';
    light = q['temIluminacao'] == true;
    active = q['ativa'] != false;
  }

  @override
  void dispose() {
    name.dispose();
    piso.dispose();
    price.dispose();
    super.dispose();
  }

  Future<void> pick() async {
    try {
      final f = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 80,
      );
      if (f == null) return;
      final b = await f.readAsBytes();
      if (b.length > 2000000) throw Exception('A foto deve ter até 2 MB.');
      if (mounted)
        setState(() {
          image = b;
          remove = false;
        });
    } catch (e) {
      if (mounted) notify(context, e);
    }
  }

  Future<void> save() async {
    final p = double.tryParse(price.text.replaceAll(',', '.'));
    if (p == null || !p.isFinite || p < 0) {
      notify(context, 'Informe um preço válido.');
      return;
    }
    setState(() => busy = true);
    try {
      await api(
        widget.q == null ? 'POST' : 'PUT',
        '/quadras',
        token: widget.token,
        data: {
          if (widget.q != null) 'id': widget.q!['id'],
          'nome': name.text,
          'piso': piso.text,
          'valorHoraCentavos': (p * 100).round(),
          'coberta': coverageValue == 'unknown' ? null : coverageValue == 'yes',
          'temIluminacao': light,
          'ativa': active,
          'removerFoto': remove,
          if (image != null) 'fotoBase64': base64Encode(image!),
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) notify(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => AlertDialog(
    title: Text(widget.q == null ? 'Nova quadra' : 'Editar quadra'),
    content: SizedBox(
      width: 500,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (image != null)
              Image.memory(image!, height: 145, fit: BoxFit.contain)
            else if (widget.q != null && !remove)
              photo(widget.q!, height: 120),
            OutlinedButton.icon(
              onPressed: busy ? null : pick,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('Selecionar foto JPG/PNG (opcional)'),
            ),
            if (image != null || widget.q?['temFoto'] == true)
              TextButton(
                onPressed: () => setState(() {
                  image = null;
                  remove = true;
                }),
                child: const Text('Remover foto'),
              ),
            const SizedBox(height: 10),
            field(name, 'Nome da quadra'),
            field(piso, 'Tipo de piso'),
            field(
              price,
              'Valor por hora (R\$)',
              keyboard: const TextInputType.numberWithOptions(decimal: true),
            ),
            DropdownButton<String>(
              isExpanded: true,
              value: coverageValue,
              items: const [
                DropdownMenuItem(
                  value: 'unknown',
                  child: Text('Cobertura não informada'),
                ),
                DropdownMenuItem(value: 'yes', child: Text('Coberta')),
                DropdownMenuItem(value: 'no', child: Text('Descoberta')),
              ],
              onChanged: (v) => setState(() => coverageValue = v!),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Iluminação'),
              value: light,
              onChanged: (v) => setState(() => light = v),
            ),
            if (widget.q != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Quadra ativa'),
                value: active,
                onChanged: (v) => setState(() => active = v),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(c),
        child: const Text('Voltar'),
      ),
      FilledButton(
        onPressed: busy ? null : save,
        child: Text(busy ? 'Salvando...' : 'Salvar'),
      ),
    ],
  );
}
