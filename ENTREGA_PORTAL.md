# AceCourt - Desenvolvimento e validação do portal

Responsável: Kelly Barbosa Botelho

## Tarefas do cronograma

- 7 - Lógica de Horários e Agenda.
- 12 - Sincronização em Tempo Real.
- 16 - Integração UI/UX e Cenários Alternativos.

## Funcionalidades implementadas

- Página inicial do AceCourt.
- Catálogo de quadras com pesquisa.
- Página individual de cada quadra.
- Cadastro e autenticação de proprietários.
- Painel administrativo do proprietário.
- Cadastro e edição de quadras.
- Seleção e armazenamento de fotografias.
- Gerenciamento de horários e disponibilidade.
- Reservas sem necessidade de login.
- Limite de duas reservas diárias por cliente.
- Prevenção de reservas duplicadas.
- Consulta de reservas por telefone e código.
- Cancelamento pelo cliente ou proprietário, com liberação do horário e registro na auditoria.
- Relatório de locações realizadas por período, com identificação dos clientes.
- Expiração de reservas pendentes.
- Sincronização automática da disponibilidade.
- Avisos de novas reservas no painel.
- Interface adaptável a dispositivos móveis.
- Estrutura de integração com WhatsApp.

## Resultados dos testes

- 25 testes automatizados da API aprovados.
- 9 testes visuais e complementares aprovados.
- 1 cenário de consulta validado por revisão manual.
- 2 testes de widgets do Flutter aprovados.
- Total: 37 validações.
- Sincronização observada: 0,91 segundo.
- Expiração e aviso de confirmação validados por simulação.

## Banco de dados

A modelagem original foi preservada.

Arquivos complementares:

- banco/03_portal.sql: migração aditiva.
- banco/04_dados_teste.sql: dados fictícios opcionais.

## Integrações pendentes

- Checkout e confirmação de pagamento: Milliany.
- Notificação ao cliente após cancelamento pelo proprietário.
- Envio real de confirmação pelo WhatsApp:
  depende das credenciais da Meta e da confirmação
  do pagamento.
- Testes finais de integração do grupo.

A aplicação constitui um protótipo acadêmico.
Os testes simulados não representam pagamentos reais.
