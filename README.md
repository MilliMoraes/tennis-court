# Quadra Livre

Sistema web de agendamento de quadras de tênis desenvolvido para a disciplina de Gerência de Projetos de Software da UFOP.

O cliente pode conferir as quadras e os horários disponíveis, reservar uma hora e consultar ou cancelar a reserva com telefone e código. O proprietário tem um painel para cadastrar quadras, organizar a agenda, acompanhar reservas e gerar relatórios de locações por período.

![Página inicial com os acessos para encontrar quadras, consultar reservas e entrar como proprietário](docs/telas/tela-inicial.png)

## Funcionalidades

- O cliente pode buscar quadras por nome ou tipo de piso, ver os horários livres por data e reservar sem cadastro.
- O proprietário pode editar quadras, gerenciar horários, cancelar reservas e consultar o histórico de alterações.
- A versão de demonstração simula pagamentos por Pix e cartão e notificações por WhatsApp.

## Tecnologias

Flutter Web na interface, Dart na API HTTP e PostgreSQL para os dados.

## Instalação

Siga o [passo a passo para instalar e rodar o projeto](INSTALAR.md).

## Telas

### Quadras disponíveis

![Catálogo com busca, características das quadras e preço por hora](docs/telas/quadras-disponiveis.png)

### Reserva

![Detalhes da quadra, seleção de data e formulário de reserva](docs/telas/reserva.png)

### Consulta de reserva

![Consulta com telefone e código fictícios, status da reserva e opção de cancelamento](docs/telas/consultar-reserva.png)

### Login do proprietário

![Formulário de acesso à área do proprietário](docs/telas/tela-login.png)

## Equipe

- Brenda Mel
- Clarissa Cesar
- Geovanna Peixoto
- Kelly Barbosa
- Milliany Rodrigues
