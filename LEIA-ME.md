# Como rodar o Quadra Livre

Instale o Git, o Flutter SDK e o PostgreSQL. Adicione o Flutter ao `PATH`. Em um terminal, clone o repositório e entre na pasta do projeto:

```bash
git clone https://github.com/MilliMoraes/tennis-court.git
cd tennis-court
```

## 1. Crie o banco

**Windows (pgAdmin)**

No pgAdmin, crie um banco vazio chamado `acecourt`. Abra o **Query Tool** desse banco e execute estes arquivos completos, um de cada vez, nesta ordem:

1. [01_modelagem.sql](banco/01_modelagem.sql)
2. [02_trava_anti_duplicidade.sql](banco/02_trava_anti_duplicidade.sql)
3. [03_portal.sql](banco/03_portal.sql)

**Linux (terminal)**

Com o PostgreSQL em execução, rode na raiz do projeto:

```bash
sudo -u postgres createdb acecourt
cat banco/01_modelagem.sql banco/02_trava_anti_duplicidade.sql banco/03_portal.sql | sudo -u postgres psql -X -v ON_ERROR_STOP=1 -d acecourt
```

Se o usuário do banco ainda não tiver senha, defina uma com `sudo -u postgres psql -c '\password postgres'`.

## 2. Inicie a API

Use a senha do usuário `postgres` da sua instalação.

**Windows (PowerShell)**

```powershell
cd api
dart pub get
$senha = Read-Host 'Senha do PostgreSQL' -AsSecureString
$env:ACECOURT_DB_SENHA = [System.Net.NetworkCredential]::new('', $senha).Password
dart run servidor.dart
```

**Linux (Bash)**

```bash
cd api
dart pub get
read -rsp 'Senha do PostgreSQL: ' ACECOURT_DB_SENHA
printf '\n'
export ACECOURT_DB_SENHA
dart run servidor.dart
```

Deixe esse terminal aberto.

## 3. Abra o aplicativo

Abra outro terminal na raiz do projeto e rode:

```bash
cd acecourt_web
flutter pub get
flutter run -d web-server
```

Abra no navegador de sua preferência o endereço exibido no terminal.
