import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:postgres/postgres.dart';
import 'configuracao.dart';
import 'pagamentos.dart';

final rng = Random.secure();
String token() => base64UrlEncode(
  List<int>.generate(32, (_) => rng.nextInt(256)),
).replaceAll('=', '');
String str(dynamic v) => v?.toString() ?? '';
String requiredText(dynamic v, String field, [int max = 150]) {
  if (v is! String || v.trim().isEmpty || v.trim().length > max)
    throw ApiError(400, 'Informe $field corretamente.');
  return v.trim();
}

int idOf(dynamic v) {
  final id = int.tryParse(str(v));
  if (id == null || id <= 0) throw ApiError(400, 'Identificador inválido.');
  return id;
}

String phone(dynamic v) {
  var p = str(v).replaceAll(RegExp(r'[^0-9]'), '');
  if ((p.length == 12 || p.length == 13) && p.startsWith('55'))
    p = p.substring(2);
  if (p.length != 10 && p.length != 11)
    throw ApiError(400, 'Informe um telefone brasileiro com DDD.');
  return p;
}

String day(dynamic v) {
  final s = str(v);
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s))
    throw ApiError(400, 'Data inválida.');
  final dt = DateTime.tryParse(s);
  if (dt == null || dt.toIso8601String().substring(0, 10) != s)
    throw ApiError(400, 'Data inválida.');
  return s;
}

class ApiError implements Exception {
  final int status;
  final String message;
  ApiError(this.status, this.message);
}

Future<void> checkDatabase(Connection db) async {
  const required = {
    'proprietarios': '01_modelagem.sql',
    'quadras': '01_modelagem.sql',
    'horarios': '01_modelagem.sql',
    'reservas': '01_modelagem.sql',
    'pagamentos': '01_modelagem.sql',
    'eventos_reserva': '01_modelagem.sql',
    'ocupacoes_horario': '02_trava_anti_duplicidade.sql',
    'acecourt_sessoes': '03_portal.sql',
    'acecourt_confirmacoes': '03_portal.sql',
    'acecourt_clientes': '05_clientes.sql',
    'acecourt_notificacoes': '04_whatsapp_simulado.sql',
  };
  final tables = await db.execute('''
    SELECT nome
    FROM (VALUES ${required.keys.map((name) => "('$name')").join(',')}) AS tabelas(nome)
    WHERE to_regclass(nome) IS NULL
    ''');
  final missing = [for (final r in tables) '${r[0]} (${required[r[0]]})'];
  final migrations = await db.execute('''
    SELECT EXISTS (
      SELECT 1 FROM pg_extension WHERE extname = 'pgcrypto'
    ), EXISTS (
      SELECT 1 FROM pg_trigger
      WHERE tgrelid = to_regclass('reservas')
        AND tgname = 'reservas_sincronizar_ocupacao'
        AND tgenabled IN ('O', 'A')
    )
  ''');
  if (migrations.single[0] != true) missing.add('pgcrypto (03_portal.sql)');
  if (migrations.single[1] != true) {
    missing.add('gatilho de ocupação (02_trava_anti_duplicidade.sql)');
  }
  final columns = await db.execute('''
    SELECT attrelid::regclass::text, attname
    FROM pg_attribute
    WHERE attrelid IN (
      to_regclass('proprietarios'), to_regclass('quadras'), to_regclass('eventos_reserva')
    ) AND attnum > 0 AND NOT attisdropped
  ''');
  final fields = {for (final r in columns) '${r[0]}.${r[1]}'};
  if (!fields.containsAll({'quadras.foto_base64', 'quadras.foto_mime'})) {
    missing.add('colunas de foto (03_portal.sql)');
  }
  if (!fields.contains('eventos_reserva.motivo')) {
    missing.add('eventos_reserva.motivo (01_modelagem.sql)');
  }
  final emailIndex = await db.execute(
    "SELECT to_regclass('proprietarios_email_unico') IS NOT NULL",
  );
  if (!fields.containsAll({
        'proprietarios.email',
        'proprietarios.senha_hash',
      }) ||
      emailIndex.single[0] != true) {
    missing.add('credenciais em proprietarios (01_modelagem.sql)');
  }
  if (missing.isNotEmpty) {
    throw FormatException(
      'Schema incompleto. Verifique: ${missing.join('; ')}.',
    );
  }
}

bool isLoopbackRequest(HttpRequest req) {
  final address = req.connectionInfo?.remoteAddress.address ?? '';
  return const {
    '127.0.0.1',
    '::1',
    'localhost',
    '::ffff:127.0.0.1',
  }.contains(address);
}

Future<void> main() async {
  Connection? db;
  HttpServer? server;
  try {
    final origins = parseCorsOrigins();
    final host = env['ACECOURT_API_HOST'] ?? '127.0.0.1';
    final demoMode = env['ACECOURT_DEMO_MODE'] == 'true';
    if (demoMode && !const {'127.0.0.1', 'localhost', '::1'}.contains(host)) {
      throw const FormatException(
        'O modo demonstração só pode ser usado com a API em endereço local.',
      );
    }
    final port = configuredPort(
      'ACECOURT_API_PORT',
      env['ACECOURT_API_PORT'] ?? env['PORT'] ?? '8080',
    );
    final connection = await connect();
    db = connection;
    await checkDatabase(connection);
    server = await HttpServer.bind(host, port);
    print('AceCourt API: http://$host:${server.port}');
    print(
      'WhatsApp em modo de demonstração: mensagens serão apenas registradas no banco.',
    );
    if (demoMode) {
      print('Acesso automático de demonstração habilitado (somente local).');
    }
    await for (final req in server) {
      await respond(req, connection, origins);
    }
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exitCode = 1;
  } on Exception catch (e) {
    stderr.writeln(
      'Falha ao iniciar ou executar a API: ${e.runtimeType}. Confira a conexão e as permissões do banco.',
    );
    exitCode = 1;
  } finally {
    await server?.close(force: true);
    await db?.close();
  }
}

Future<Map<String, dynamic>> body(HttpRequest req) async {
  final bytes = <int>[];
  await for (final chunk in req) {
    bytes.addAll(chunk);
    if (bytes.length > 3000000) throw ApiError(413, 'Arquivo muito grande.');
  }
  final v = jsonDecode(utf8.decode(bytes));
  if (v is! Map<String, dynamic>) throw ApiError(400, 'Envie um objeto JSON.');
  return v;
}

void json(HttpResponse res, Object? data, [int status = 200]) {
  res.statusCode = status;
  res.write(jsonEncode(data));
}

Object? serialize(Object? v) => v is DateTime ? v.toUtc().toIso8601String() : v;
Map<String, dynamic> row(ResultRow r) =>
    r.toColumnMap().map((k, v) => MapEntry(k, serialize(v)));
const courtColumns =
    'id, proprietario_id, nome, piso, coberta, tem_iluminacao, valor_hora_centavos, ativa, (foto_base64 IS NOT NULL) AS tem_foto';
Map<String, dynamic> court(ResultRow r) {
  final d = row(r);
  return {
    'id': str(d['id']),
    'proprietarioId': str(d['proprietario_id']),
    'nome': d['nome'],
    'piso': d['piso'],
    'coberta': d['coberta'],
    'temIluminacao': d['tem_iluminacao'],
    'valorHoraCentavos': d['valor_hora_centavos'],
    'ativa': d['ativa'],
    'temFoto': d['tem_foto'],
  };
}

Future<int> owner(HttpRequest req, Connection db) async {
  final h = req.headers.value('authorization') ?? '';
  if (!h.startsWith('Bearer ') || h.length > 150)
    throw ApiError(401, 'Entre na sua conta de proprietário.');
  final rs = await db.execute(
    Sql.named(
      "SELECT proprietario_id FROM acecourt_sessoes WHERE token_hash=encode(digest(@token,'sha256'),'hex') AND expira_em>now()",
    ),
    parameters: {'token': h.substring(7)},
  );
  if (rs.isEmpty) throw ApiError(401, 'Sessão inválida ou expirada.');
  return idOf(rs.single[0]);
}

Future<Map<String, dynamic>> session(Session db, int id, String name) async {
  final t = token();
  await db.execute(
    Sql.named(
      "INSERT INTO acecourt_sessoes(token_hash,proprietario_id,expira_em) VALUES(encode(digest(@token,'sha256'),'hex'),@id,now()+interval '12 hours')",
    ),
    parameters: {'token': t, 'id': id},
  );
  return {'token': t, 'id': str(id), 'nome': name};
}

Future<void> expire(Connection db) async {
  await db.execute(
    "UPDATE reservas SET status='expirada' WHERE status='pendente' AND expira_em<=now()",
  );
  await db.execute(
    "UPDATE acecourt_confirmacoes c SET codigo_pendente=NULL FROM reservas r WHERE r.id=c.reserva_id AND r.status IN ('expirada','cancelada') AND c.codigo_pendente IS NOT NULL",
  );
}

String cancellationCondition({required bool byOwner}) =>
    '''
  h.inicio > clock_timestamp()
  AND (
    (r.status = 'pendente' AND r.expira_em > clock_timestamp())
    OR (r.status = 'confirmada'
        ${byOwner ? '' : "AND h.inicio >= clock_timestamp() + interval '24 hours'"})
  )
''';

const reservationAccess = '''
  (r.telefone_normalizado = @tel OR r.telefone_normalizado = '55' || @tel)
  AND (r.hash_codigo_acesso = encode(digest(@codigo, 'sha256'), 'hex')
       OR r.hash_codigo_acesso = md5(@codigo))
''';

Future<Map<String, Object?>> cancelReservation(
  Connection db,
  int id,
  String? reason, {
  int? ownerId,
  String? telephone,
  String? code,
}) => db.runTx((tx) async {
  final byOwner = ownerId != null;
  final access = byOwner ? 'q.proprietario_id = @owner' : reservationAccess;
  final locked = await tx.execute(
    Sql.named('''
      SELECT
        r.status,
        r.nome_cliente,
        r.telefone_normalizado,
        q.nome,
        to_char(
          h.inicio AT TIME ZONE 'America/Sao_Paulo',
          'DD/MM/YYYY "às" HH24:MI'
        ) AS inicio_local,
        EXISTS(
          SELECT 1 FROM acecourt_confirmacoes c
          WHERE c.reserva_id = r.id
        ) AS whatsapp_aceito
      FROM reservas r
      JOIN horarios h ON h.id = r.horario_id
      JOIN quadras q ON q.id = h.quadra_id
      WHERE r.id = @id AND ($access)
      FOR UPDATE OF r
    '''),
    parameters: {
      'id': id,
      if (byOwner) 'owner': ownerId,
      if (!byOwner) 'tel': telephone,
      if (!byOwner) 'codigo': code,
    },
  );
  if (locked.isEmpty) throw ApiError(404, 'Reserva não encontrada.');
  if (locked.single[0] != 'cancelada') {
    final updated = await tx.execute(
      Sql.named('''
        UPDATE reservas r SET status = 'cancelada'
        FROM horarios h
        WHERE r.id = @id AND h.id = r.horario_id
          AND ${cancellationCondition(byOwner: byOwner)}
        RETURNING r.id
      '''),
      parameters: {'id': id},
    );
    if (updated.isEmpty) {
      throw ApiError(409, 'Esta reserva não pode mais ser cancelada.');
    }
    await tx.execute(
      Sql.named('''
        INSERT INTO eventos_reserva (reserva_id, tipo, origem, motivo)
        VALUES (@id, 'reserva_cancelada', @origem, CAST(@motivo AS text))
      '''),
      parameters: {
        'id': id,
        'origem': byOwner ? 'proprietario' : 'cliente',
        'motivo': reason,
      },
    );

    if (locked.single[5] == true) {
      final nome = str(locked.single[1]);
      final telefone = '55${str(locked.single[2])}';
      final quadra = str(locked.single[3]);
      final inicio = str(locked.single[4]);
      final origem = byOwner ? 'proprietário' : 'cliente';
      final motivo = reason == null || reason.trim().isEmpty
          ? 'Não informado'
          : reason.trim();
      final mensagem = [
        'Olá, $nome! Sua reserva no AceCourt foi cancelada.',
        'Quadra: $quadra',
        'Data e horário: $inicio',
        'Cancelamento solicitado por: $origem.',
        'Motivo: $motivo',
      ].join('\n');

      await tx.execute(
        Sql.named('''
          INSERT INTO acecourt_notificacoes (
            reserva_id, telefone_destino, tipo, mensagem
          )
          VALUES (@id, @telefone, 'reserva_cancelada', @mensagem)
        '''),
        parameters: {'id': id, 'telefone': telefone, 'mensagem': mensagem},
      );
    }

    await tx.execute(
      Sql.named('''
        UPDATE acecourt_confirmacoes SET codigo_pendente = NULL
        WHERE reserva_id = @id AND codigo_pendente IS NOT NULL
      '''),
      parameters: {'id': id},
    );
  }
  return {'id': str(id), 'status': 'cancelada', 'pode_cancelar': false};
});

Future<void> respond(
  HttpRequest req,
  Connection db,
  Set<String> corsOrigins,
) async {
  final res = req.response;
  res.headers.contentType = ContentType.json;
  final origin = req.headers.value('Origin');
  final corsAllowed = origin != null && allowsCors(origin, corsOrigins);
  res.headers.set('Vary', 'Origin');
  if (corsAllowed) {
    res.headers.set('Access-Control-Allow-Origin', origin);
    res.headers.set(
      'Access-Control-Allow-Headers',
      'Content-Type, Authorization',
    );
    res.headers.set('Access-Control-Allow-Methods', 'GET, POST, PUT, OPTIONS');
  }
  res.headers.set('Cache-Control', 'no-store');
  final path = req.uri.path;
  final method = req.method;
  final q = req.uri.queryParameters;
  try {
    if (method == 'OPTIONS') {
      res.statusCode = origin == null || corsAllowed ? 204 : 403;
      return;
    }
    if (path == '/health' && method == 'GET') {
      await db.execute('SELECT 1');
      json(res, {'ok': true});
      return;
    }
    if (method == 'POST' &&
        (path == '/cliente/cadastro' || path == '/cliente/login')) {
      final registration = path == '/cliente/cadastro';
      final data = await body(req);
      final email = requiredText(data['email'], 'e-mail', 254).toLowerCase();
      final password = data['senha'];
      if (password is! String ||
          password.length < 8 ||
          utf8.encode(password).length > 72) {
        throw ApiError(
          400,
          'Use uma senha com pelo menos 8 caracteres e até 72 bytes.',
        );
      }
      if (registration &&
          !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
        throw ApiError(400, 'E-mail inválido.');
      }
      final rows = await db.execute(
        Sql.named(
          registration
              ? '''
              INSERT INTO acecourt_clientes (nome, email, senha_hash)
              VALUES (@nome, @email, crypt(@senha, gen_salt('bf', 12)))
              ON CONFLICT (lower(email)) DO NOTHING
              RETURNING id, nome
              '''
              : '''
              SELECT id, nome FROM acecourt_clientes
              WHERE lower(email) = @email AND senha_hash = crypt(@senha, senha_hash)
              ''',
        ),
        parameters: {
          'email': email,
          'senha': password,
          if (registration) 'nome': requiredText(data['nome'], 'nome'),
        },
      );
      if (rows.isEmpty) {
        throw registration
            ? ApiError(409, 'Já existe uma conta com este e-mail.')
            : ApiError(401, 'E-mail ou senha incorretos.');
      }
      json(res, {
        'id': str(rows.single[0]),
        'nome': rows.single[1],
      }, registration ? 201 : 200);
      return;
    }
    if (path == '/auth/demo/status' && method == 'GET') {
      json(res, {
        'enabled':
            env['ACECOURT_DEMO_MODE'] == 'true' && isLoopbackRequest(req),
      });
      return;
    }
    if (path == '/auth/demo' && method == 'POST') {
      if (env['ACECOURT_DEMO_MODE'] != 'true' || !isLoopbackRequest(req)) {
        throw ApiError(404, 'Modo demonstração indisponível.');
      }
      final rs = await db.execute(
        Sql.named('''
          SELECT DISTINCT p.id, p.nome
          FROM proprietarios p
          JOIN quadras q ON q.proprietario_id = p.id
          WHERE lower(btrim(q.nome)) = lower(@nome)
            AND q.ativa = TRUE
          ORDER BY p.id
          LIMIT 2
        '''),
        parameters: {'nome': '01 - Central (teste)'},
      );
      if (rs.isEmpty) {
        throw ApiError(
          404,
          'Não encontrei a conta proprietária da quadra 01 - Central (teste).',
        );
      }
      if (rs.length > 1) {
        throw ApiError(
          409,
          'Há mais de uma conta proprietária para a quadra de teste.',
        );
      }
      json(res, await session(db, idOf(rs.single[0]), str(rs.single[1])));
      return;
    }
    if (path == '/auth/cadastro' && method == 'POST') {
      final b = await body(req);
      final name = requiredText(b['nome'], 'nome');
      final email = requiredText(b['email'], 'e-mail', 254).toLowerCase();
      final pw = b['senha'];
      if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email))
        throw ApiError(400, 'E-mail inválido.');
      if (pw is! String || pw.length < 8 || utf8.encode(pw).length > 72)
        throw ApiError(
          400,
          'Use uma senha com pelo menos 8 caracteres e até 72 bytes.',
        );
      final credentials = await db.runTx((tx) async {
        final rs = await tx.execute(
          Sql.named('''
            INSERT INTO proprietarios (nome, email, senha_hash)
            VALUES (@nome, @email, crypt(@senha, gen_salt('bf', 12)))
            ON CONFLICT (lower(email)) DO NOTHING
            RETURNING id
          '''),
          parameters: {'nome': name, 'email': email, 'senha': pw},
        );
        if (rs.isEmpty) {
          throw ApiError(409, 'Já existe uma conta com este e-mail.');
        }
        return session(tx, idOf(rs.single[0]), name);
      });
      json(res, credentials, 201);
      return;
    }
    if (path == '/auth/login' && method == 'POST') {
      final b = await body(req);
      final email = requiredText(b['email'], 'e-mail', 254).toLowerCase();
      final pw = b['senha'];
      if (pw is! String || utf8.encode(pw).length > 72)
        throw ApiError(401, 'Credenciais inválidas.');
      final rs = await db.execute(
        Sql.named('''
          SELECT id, nome FROM proprietarios
          WHERE lower(email) = @email AND senha_hash = crypt(@senha, senha_hash)
        '''),
        parameters: {'email': email, 'senha': pw},
      );
      if (rs.length != 1) throw ApiError(401, 'E-mail ou senha incorretos.');
      json(res, await session(db, idOf(rs.single[0]), str(rs.single[1])));
      return;
    }
    if (path == '/auth/sair' && method == 'POST') {
      await owner(req, db);
      final t = req.headers.value('authorization')!.substring(7);
      await db.execute(
        Sql.named(
          "DELETE FROM acecourt_sessoes WHERE token_hash=encode(digest(@token,'sha256'),'hex')",
        ),
        parameters: {'token': t},
      );
      json(res, {'ok': true});
      return;
    }
    if (path == '/quadras' && method == 'GET') {
      final rs = await db.execute(
        'SELECT $courtColumns FROM quadras WHERE ativa=TRUE ORDER BY nome,id',
      );
      json(res, rs.map(court).toList());
      return;
    }
    if (path == '/proprietario/quadras' && method == 'GET') {
      final id = await owner(req, db);
      final rs = await db.execute(
        Sql.named(
          'SELECT $courtColumns FROM quadras WHERE proprietario_id=@id ORDER BY nome,id',
        ),
        parameters: {'id': id},
      );
      json(res, rs.map(court).toList());
      return;
    }
    if (path == '/quadras/foto' && method == 'GET') {
      final rs = await db.execute(
        Sql.named(
          'SELECT foto_base64,foto_mime FROM quadras WHERE id=@id AND ativa AND foto_base64 IS NOT NULL',
        ),
        parameters: {'id': idOf(q['id'])},
      );
      if (rs.isEmpty) throw ApiError(404, 'Foto não encontrada.');
      res.headers.contentType = ContentType.parse(str(rs.single[1]));
      res.headers.set('X-Content-Type-Options', 'nosniff');
      res.add(base64Decode(str(rs.single[0])));
      return;
    }
    if (path == '/quadras' && (method == 'POST' || method == 'PUT')) {
      final pid = await owner(req, db);
      final b = await body(req);
      final nome = requiredText(b['nome'], 'nome da quadra');
      final piso = requiredText(b['piso'], 'tipo de piso');
      final preco = b['valorHoraCentavos'];
      final cob = b['coberta'];
      final luz = b['temIluminacao'] ?? false;
      if (preco is! int ||
          preco < 0 ||
          preco > 2147483647 ||
          (cob != null && cob is! bool) ||
          luz is! bool)
        throw ApiError(400, 'Características ou preço inválidos.');
      String? foto;
      String? mime;
      if (b['fotoBase64'] != null) {
        foto = requiredText(b['fotoBase64'], 'foto', 2800000);
        final bytes = base64Decode(foto);
        if (bytes.length > 2000000) throw ApiError(413, 'Foto de até 2 MB.');
        if (bytes.length > 8 &&
            bytes[0] == 255 &&
            bytes[1] == 216 &&
            bytes[2] == 255) {
          mime = 'image/jpeg';
        } else if (bytes.length > 8 &&
            [
              137,
              80,
              78,
              71,
              13,
              10,
              26,
              10,
            ].asMap().entries.every((e) => bytes[e.key] == e.value)) {
          mime = 'image/png';
        } else {
          throw ApiError(400, 'Envie uma imagem JPG ou PNG.');
        }
      }
      final params = <String, dynamic>{
        'pid': pid,
        'nome': nome,
        'piso': piso,
        'cob': cob,
        'luz': luz,
        'preco': preco,
        'foto': foto,
        'mime': mime,
      };
      final Result rs;
      if (method == 'POST') {
        rs = await db.execute(
          Sql.named(
            'INSERT INTO quadras(proprietario_id,nome,piso,coberta,tem_iluminacao,valor_hora_centavos,foto_base64,foto_mime) VALUES(@pid,@nome,@piso,CAST(@cob AS boolean),@luz,@preco,CAST(@foto AS text),CAST(@mime AS text)) RETURNING $courtColumns',
          ),
          parameters: params,
        );
      } else {
        params['id'] = idOf(b['id']);
        params['remover'] = b['removerFoto'] == true;
        params['ativa'] = b['ativa'] != false;
        rs = await db.execute(
          Sql.named(
            'UPDATE quadras SET nome=@nome,piso=@piso,coberta=CAST(@cob AS boolean),tem_iluminacao=@luz,valor_hora_centavos=@preco,ativa=@ativa,foto_base64=CASE WHEN @remover THEN NULL ELSE COALESCE(CAST(@foto AS text),foto_base64) END,foto_mime=CASE WHEN @remover THEN NULL ELSE COALESCE(CAST(@mime AS text),foto_mime) END WHERE id=@id AND proprietario_id=@pid RETURNING $courtColumns',
          ),
          parameters: params,
        );
      }
      if (rs.isEmpty) throw ApiError(404, 'Quadra não encontrada.');
      json(res, court(rs.single), method == 'POST' ? 201 : 200);
      return;
    }
    if (path == '/horarios' && method == 'GET') {
      await expire(db);
      final id = idOf(q['quadraId']);
      final d = day(q['data']);
      final rs = await db.execute(
        Sql.named(
          '''SELECT h.id,h.inicio,h.fim FROM horarios h JOIN quadras q ON q.id=h.quadra_id WHERE h.quadra_id=@id AND q.ativa AND h.disponibilizado AND h.inicio>now() AND (h.inicio AT TIME ZONE 'America/Sao_Paulo')::date=CAST(@data AS date) AND NOT EXISTS(SELECT 1 FROM ocupacoes_horario o WHERE o.horario_id=h.id) ORDER BY h.inicio''',
        ),
        parameters: {'id': id, 'data': d},
      );
      json(
        res,
        rs.map((r) {
          final m = row(r);
          return {'id': str(m['id']), 'inicio': m['inicio'], 'fim': m['fim']};
        }).toList(),
      );
      return;
    }
    if (path == '/horarios' && method == 'POST') {
      final pid = await owner(req, db);
      final b = await body(req);
      final id = idOf(b['quadraId']);
      final s = str(b['inicio']);
      final dt = DateTime.tryParse(s);
      if (dt == null ||
          !RegExp(r'T\d\d:00:00(?:\.000)?(?:Z|[+-]\d\d:\d\d)$').hasMatch(s) ||
          !dt.isAfter(DateTime.now()))
        throw ApiError(400, 'Informe um horário futuro, em hora inteira.');
      final rs = await db.execute(
        Sql.named(
          '''INSERT INTO horarios(quadra_id,inicio,fim) SELECT id,CAST(@inicio AS timestamptz),CAST(@inicio AS timestamptz)+interval '1 hour' FROM quadras WHERE id=@id AND proprietario_id=@pid AND ativa ON CONFLICT(quadra_id,inicio) DO NOTHING RETURNING id,inicio,fim''',
        ),
        parameters: {
          'id': id,
          'pid': pid,
          'inicio': dt.toUtc().toIso8601String(),
        },
      );
      if (rs.isEmpty)
        throw ApiError(409, 'Quadra indisponível ou horário já cadastrado.');
      json(res, row(rs.single), 201);
      return;
    }
    if (path == '/proprietario/agenda' && method == 'GET') {
      await expire(db);
      final pid = await owner(req, db);
      final id = idOf(q['quadraId']);
      final d = day(q['data']);
      final rs = await db.execute(
        Sql.named(
          '''SELECT h.id,h.inicio,h.fim,h.disponibilizado,r.id AS reserva_id,r.nome_cliente,r.status FROM horarios h JOIN quadras q ON q.id=h.quadra_id LEFT JOIN ocupacoes_horario o ON o.horario_id=h.id LEFT JOIN reservas r ON r.id=o.reserva_id WHERE q.proprietario_id=@pid AND q.id=@id AND (h.inicio AT TIME ZONE 'America/Sao_Paulo')::date=CAST(@data AS date) ORDER BY h.inicio''',
        ),
        parameters: {'pid': pid, 'id': id, 'data': d},
      );
      json(res, rs.map(row).toList());
      return;
    }
    if (path == '/horarios' && method == 'PUT') {
      final pid = await owner(req, db);
      final b = await body(req);
      final id = idOf(b['id']);
      final available = b['disponibilizado'];
      if (available is! bool) throw ApiError(400, 'Disponibilidade inválida.');
      final rs = await db.execute(
        Sql.named(
          '''UPDATE horarios h SET disponibilizado=@disp FROM quadras q WHERE q.id=h.quadra_id AND q.proprietario_id=@pid AND h.id=@id AND h.inicio>now() AND NOT EXISTS(SELECT 1 FROM ocupacoes_horario o WHERE o.horario_id=h.id) RETURNING h.id''',
        ),
        parameters: {'disp': available, 'pid': pid, 'id': id},
      );
      if (rs.isEmpty)
        throw ApiError(409, 'Horário reservado, passado ou não encontrado.');
      json(res, {'ok': true});
      return;
    }
    if (path == '/reservas' && method == 'POST') {
      final b = await body(req);
      final hid = idOf(b['horarioId']);
      final nome = requiredText(b['nomeCliente'], 'nome completo');
      if (nome.split(RegExp(r'\s+')).length < 2)
        throw ApiError(400, 'Informe nome e sobrenome.');
      final tel = phone(b['telefone']);
      final code = token();
      await expire(db);
      final created = await db.runTx((tx) async {
        final hrs = await tx.execute(
          Sql.named(
            '''SELECT (h.inicio AT TIME ZONE 'America/Sao_Paulo')::date::text AS dia FROM horarios h JOIN quadras q ON q.id=h.quadra_id WHERE h.id=@id AND h.disponibilizado AND q.ativa AND h.inicio>now() FOR UPDATE OF h''',
          ),
          parameters: {'id': hid},
        );
        if (hrs.isEmpty) throw ApiError(409, 'Horário indisponível.');
        final d = str(hrs.single[0]);
        await tx.execute(
          Sql.named('SELECT pg_advisory_xact_lock(hashtextextended(@chave,0))'),
          parameters: {'chave': '$tel:$d'},
        );
        final counts = await tx.execute(
          Sql.named(
            '''SELECT count(*) FROM reservas r JOIN horarios h ON h.id=r.horario_id WHERE (CASE WHEN length(r.telefone_normalizado) IN (12,13) AND left(r.telefone_normalizado,2)='55' THEN substring(r.telefone_normalizado FROM 3) ELSE r.telefone_normalizado END)=@tel AND (h.inicio AT TIME ZONE 'America/Sao_Paulo')::date=CAST(@dia AS date) AND r.status IN ('pendente','confirmada','concluida')''',
          ),
          parameters: {'tel': tel, 'dia': d},
        );
        if (int.parse(str(counts.single[0])) >= 2)
          throw ApiError(409, 'Limite de duas reservas por cliente no dia.');
        final rs = await tx.execute(
          Sql.named(
            '''INSERT INTO reservas(horario_id,nome_cliente,telefone_normalizado,status,expira_em,hash_codigo_acesso) VALUES(@id,@nome,@tel,'pendente',now()+interval '15 minutes',encode(digest(@codigo,'sha256'),'hex')) RETURNING id,status,criada_em,expira_em''',
          ),
          parameters: {'id': hid, 'nome': nome, 'tel': tel, 'codigo': code},
        );
        final m = row(rs.single);
        if (b['whatsapp'] == true) {
          await tx.execute(
            Sql.named(
              'INSERT INTO acecourt_confirmacoes(reserva_id,codigo_pendente) VALUES(@id,@codigo)',
            ),
            parameters: {'id': idOf(m['id']), 'codigo': code},
          );
        }
        return {
          'id': str(m['id']),
          'horarioId': str(hid),
          'status': m['status'],
          'criadaEm': m['criada_em'],
          'expiraEm': m['expira_em'],
          'codigoAcesso': code,
        };
      });
      json(res, created, 201);
      return;
    }

    if (path == '/pagamentos' && method == 'POST') {
      final b = await body(req);
      final rid = idOf(b['reservaId']);
      final tel = phone(b['telefone']);
      final codigo = requiredText(b['codigo'], 'código de acesso', 200);
      final metodo = str(b['metodo']);

      if (!ConfigPagamento.metodoValido(metodo)) {
        throw ApiError(400, 'Método de pagamento inválido.');
      }

      await expire(db);

      final resultado = await db.runTx((tx) async {
        final reservas = await tx.execute(
          Sql.named('''
            SELECT
              r.id,
              r.status,
              q.valor_hora_centavos,
              r.nome_cliente,
              r.telefone_normalizado,
              q.nome,
              to_char(
                h.inicio AT TIME ZONE 'America/Sao_Paulo',
                'DD/MM/YYYY "às" HH24:MI'
              ) AS inicio_local,
              c.codigo_pendente,
              (c.reserva_id IS NOT NULL) AS whatsapp_aceito
            FROM reservas r
            JOIN horarios h ON h.id = r.horario_id
            JOIN quadras q ON q.id = h.quadra_id
            LEFT JOIN acecourt_confirmacoes c ON c.reserva_id = r.id
            WHERE r.id = @id
              AND r.telefone_normalizado = @tel
              AND r.hash_codigo_acesso =
                  encode(digest(@codigo, 'sha256'), 'hex')
              AND r.expira_em > now()
              AND h.inicio > now()
            FOR UPDATE OF r
          '''),
          parameters: {'id': rid, 'tel': tel, 'codigo': codigo},
        );

        if (reservas.isEmpty) {
          throw ApiError(404, 'Reserva não encontrada ou expirada.');
        }

        final reserva = reservas.single;

        if (reserva[1] != 'pendente') {
          throw ApiError(409, 'A reserva não está pendente.');
        }

        final valor = int.parse(str(reserva[2]));

        final pagamento = ServicoPagamento.processar(
          metodo: metodo,
          valorCentavos: valor,
          simularAprovacao: b['simularAprovacao'] == true,
        );

        final registros = await tx.execute(
          Sql.named('''
            INSERT INTO pagamentos (
              reserva_id,
              metodo,
              valor_centavos,
              status,
              referencia_externa,
              confirmado_em
            )
            VALUES (
              @id, @metodo, @valor, @status, @referencia,
              CASE WHEN @status = 'aprovado'
                   THEN now() ELSE NULL END
            )
            RETURNING id
          '''),
          parameters: {
            'id': rid,
            'metodo': metodo,
            'valor': valor,
            'status': pagamento.status,
            'referencia': pagamento.referencia,
          },
        );

        if (pagamento.status == 'aprovado') {
          await tx.execute(
            Sql.named('''
              UPDATE reservas
              SET status = 'confirmada'
              WHERE id = @id
            '''),
            parameters: {'id': rid},
          );
        }

        await tx.execute(
          Sql.named('''
            INSERT INTO eventos_reserva (
              reserva_id, tipo, origem
            )
            VALUES (@id, @tipo, 'sistema')
          '''),
          parameters: {'id': rid, 'tipo': 'pagamento_${pagamento.status}'},
        );

        if (pagamento.status == 'aprovado' && reserva[8] == true) {
          final nome = str(reserva[3]);
          final telefone = '55${str(reserva[4])}';
          final quadra = str(reserva[5]);
          final inicio = str(reserva[6]);
          final codigoReserva = str(reserva[7]);
          final codigoText = codigoReserva.isEmpty
              ? ''
              : '\nCódigo de acesso: $codigoReserva\n'
                    'Guarde este código para consultar ou cancelar sua reserva.';
          final mensagem = [
            'Olá, $nome! Seu pagamento foi aprovado e sua reserva no AceCourt está confirmada.',
            'Quadra: $quadra',
            'Data e horário: $inicio',
            if (codigoText.isNotEmpty) codigoText.trim(),
          ].join('\n');

          await tx.execute(
            Sql.named('''
              INSERT INTO acecourt_notificacoes (
                reserva_id, telefone_destino, tipo, mensagem
              )
              VALUES (@id, @telefone, 'reserva_confirmada', @mensagem)
            '''),
            parameters: {'id': rid, 'telefone': telefone, 'mensagem': mensagem},
          );

          await tx.execute(
            Sql.named('''
              UPDATE acecourt_confirmacoes
              SET codigo_pendente = NULL
              WHERE reserva_id = @id
            '''),
            parameters: {'id': rid},
          );
        }

        return {
          'id': str(registros.single[0]),
          'reservaId': str(rid),
          'metodo': metodo,
          'valorCentavos': valor,
          'status': pagamento.status,
          'referencia': pagamento.referencia,
          'simulado': true,
          'statusReserva': pagamento.status == 'aprovado'
              ? 'confirmada'
              : 'pendente',
        };
      });

      json(res, resultado, 201);
      return;
    }

    if (path == '/reservas/cancelar' && method == 'POST') {
      final b = await body(req);
      final reason = b['motivo'];
      json(
        res,
        await cancelReservation(
          db,
          idOf(b['reservaId']),
          reason == null ? null : requiredText(reason, 'motivo', 500),
          telephone: phone(b['telefone']),
          code: requiredText(b['codigo'], 'código de acesso', 200),
        ),
      );
      return;
    }

    final ownerCancellation = RegExp(
      r'^/proprietario/reservas/(\d+)/cancelar$',
    ).firstMatch(path);
    if (ownerCancellation != null && method == 'POST') {
      final pid = await owner(req, db);
      final b = await body(req);
      json(
        res,
        await cancelReservation(
          db,
          idOf(ownerCancellation.group(1)),
          requiredText(b['motivo'], 'motivo', 500),
          ownerId: pid,
        ),
      );
      return;
    }

    if (path == '/reservas/consulta' && method == 'POST') {
      await expire(db);
      final b = await body(req);
      final tel = phone(b['telefone']);
      final code = requiredText(b['codigo'], 'código de acesso', 200);
      final rs = await db.execute(
        Sql.named(
          '''SELECT r.id,r.status,r.nome_cliente,h.inicio,h.fim,q.nome AS quadra,q.valor_hora_centavos,
            CASE
              WHEN EXISTS (
                SELECT 1 FROM acecourt_notificacoes n WHERE n.reserva_id = r.id
              ) THEN 'mensagem simulada registrada'
              WHEN c.reserva_id IS NOT NULL AND r.status = 'expirada'
                THEN 'não enviada: reserva expirada'
              WHEN c.reserva_id IS NOT NULL THEN 'aguardando evento'
              ELSE 'não solicitado'
            END AS status_envio,
            (${cancellationCondition(byOwner: false)}) AS pode_cancelar,
            h.inicio - interval '24 hours' AS prazo_cancelamento
            FROM reservas r
            JOIN horarios h ON h.id=r.horario_id
            JOIN quadras q ON q.id=h.quadra_id
            LEFT JOIN acecourt_confirmacoes c ON c.reserva_id=r.id
            WHERE $reservationAccess''',
        ),
        parameters: {'tel': tel, 'codigo': code},
      );
      if (rs.isEmpty)
        throw ApiError(404, 'Reserva não encontrada com esses dados.');
      json(res, row(rs.first));
      return;
    }

    if (path == '/proprietario/relatorios/locacoes' && method == 'GET') {
      final pid = await owner(req, db);
      final inicio = day(q['inicio']);
      final fim = day(q['fim']);
      if (inicio.compareTo(fim) > 0) {
        throw ApiError(
          400,
          'A data inicial deve ser anterior ou igual à final.',
        );
      }

      final locacoes = await db.execute(
        Sql.named('''
          SELECT r.id, r.nome_cliente, r.telefone_normalizado,
                 q.nome AS quadra, h.inicio, h.fim
          FROM reservas r
          JOIN horarios h ON h.id = r.horario_id
          JOIN quadras q ON q.id = h.quadra_id
          WHERE q.proprietario_id = @pid
            AND r.status IN ('confirmada', 'concluida')
            AND h.fim <= now()
            AND h.inicio >=
                (CAST(@inicio AS date)::timestamp AT TIME ZONE 'America/Sao_Paulo')
            AND h.inicio <
                ((CAST(@fim AS date) + 1)::timestamp AT TIME ZONE 'America/Sao_Paulo')
          ORDER BY h.inicio DESC, r.id DESC
        '''),
        parameters: {'pid': pid, 'inicio': inicio, 'fim': fim},
      );
      json(res, locacoes.map(row).toList());
      return;
    }

    if (path == '/proprietario/notificacoes' && method == 'GET') {
      final pid = await owner(req, db);
      final registros = await db.execute(
        Sql.named('''
          SELECT
            n.id,
            n.reserva_id,
            n.telefone_destino,
            n.tipo,
            n.mensagem,
            n.canal,
            n.status,
            n.criado_em,
            r.nome_cliente,
            q.nome AS quadra
          FROM acecourt_notificacoes n
          JOIN reservas r ON r.id = n.reserva_id
          JOIN horarios h ON h.id = r.horario_id
          JOIN quadras q ON q.id = h.quadra_id
          WHERE q.proprietario_id = @pid
          ORDER BY n.criado_em DESC, n.id DESC
          LIMIT 200
        '''),
        parameters: {'pid': pid},
      );
      json(res, registros.map(row).toList());
      return;
    }

    if (path == '/proprietario/auditoria' && method == 'GET') {
      final pid = await owner(req, db);

      final registros = await db.execute(
        Sql.named('''
          SELECT
            e.id,
            e.reserva_id,
            e.tipo,
            e.ocorrido_em,
            e.origem,
            e.motivo,
            q.nome AS quadra
          FROM eventos_reserva e
          JOIN reservas r ON r.id = e.reserva_id
          JOIN horarios h ON h.id = r.horario_id
          JOIN quadras q ON q.id = h.quadra_id
          WHERE q.proprietario_id = @pid
          ORDER BY e.ocorrido_em DESC, e.id DESC
          LIMIT 200
        '''),
        parameters: {'pid': pid},
      );

      json(res, registros.map(row).toList());
      return;
    }

    if (path == '/proprietario/notificacoes/cadastros' && method == 'GET') {
      await owner(req, db);
      final registrations = await db.execute(
        'SELECT id FROM acecourt_clientes ORDER BY id DESC LIMIT 50',
      );
      json(res, [
        for (final registration in registrations) str(registration[0]),
      ]);
      return;
    }

    if (path == '/proprietario/reservas' && method == 'GET') {
      await expire(db);
      final pid = await owner(req, db);
      final rs = await db.execute(
        Sql.named(
          '''SELECT r.id,r.nome_cliente,r.telefone_normalizado,r.status,h.inicio,h.fim,q.nome AS quadra, (${cancellationCondition(byOwner: true)}) AS pode_cancelar FROM reservas r JOIN horarios h ON h.id=r.horario_id JOIN quadras q ON q.id=h.quadra_id WHERE q.proprietario_id=@pid AND r.status IN ('pendente','confirmada','concluida','cancelada','expirada') ORDER BY r.criada_em DESC LIMIT 200''',
        ),
        parameters: {'pid': pid},
      );
      json(res, rs.map(row).toList());
      return;
    }
    throw ApiError(404, 'Rota não implementada.');
  } on ApiError catch (e) {
    json(res, {'erro': e.message}, e.status);
  } on FormatException {
    json(res, {'erro': 'Dados inválidos.'}, 400);
  } on ServerException catch (e) {
    if (['23505', '23P01'].contains(e.code)) {
      json(res, {'erro': 'Cadastro duplicado ou horário já ocupado.'}, 409);
    } else if (['23503', '23514', '22007', '22008'].contains(e.code)) {
      json(res, {'erro': 'Dados incompatíveis com o banco.'}, 400);
    } else {
      stderr.writeln('Erro SQL ${e.code}');
      json(res, {'erro': 'Falha no banco de dados.'}, 500);
    }
  } catch (_) {
    json(res, {'erro': 'Falha interna.'}, 500);
  } finally {
    await res.close();
  }
}
