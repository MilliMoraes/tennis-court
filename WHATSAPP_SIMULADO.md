# WhatsApp em modo simulado — AceCourt

## Objetivo

Demonstrar o fluxo de comunicação do AceCourt em um projeto acadêmico, sem
depender de uma conta empresarial da Meta, número de WhatsApp Business,
credenciais, modelos aprovados ou chamadas externas.

## Funcionamento

- O cliente pode marcar o consentimento para receber mensagens demonstrativas.
- Quando o pagamento simulado é aprovado, o sistema registra uma mensagem de
  confirmação com quadra, data, horário e código de acesso.
- Quando uma reserva é cancelada pelo cliente ou pelo proprietário, o sistema
  registra uma mensagem de cancelamento.
- Quando o pagamento é recusado, a reserva não é confirmada e nenhuma mensagem
  de confirmação é registrada.
- O proprietário consulta o histórico na opção **WhatsApp simulado** do painel.

## Transparência da simulação

As mensagens são gravadas na tabela `acecourt_notificacoes`, com status
`simulada`. O sistema não chama a Graph API da Meta e não envia mensagens para
números reais. O histórico é uma prévia demonstrativa do conteúdo que seria
enviado em uma integração real.

## Banco de dados

Aplicar `banco/04_whatsapp_simulado.sql` depois das migrações anteriores
(`01_modelagem.sql`, `02_trava_anti_duplicidade.sql` e `03_portal.sql`).

## Demonstração sugerida

1. Criar uma reserva e marcar o consentimento.
2. Simular o pagamento aprovado e conferir a mensagem de confirmação.
3. Cancelar a reserva e conferir a mensagem de cancelamento.
4. Criar outra reserva, marcar o consentimento e simular o pagamento recusado.
   Conferir que não foi criada mensagem de confirmação e que o pagamento
   recusado permanece registrado na auditoria.
