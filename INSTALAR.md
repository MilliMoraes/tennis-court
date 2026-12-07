# Instalar e rodar o Quadra Livre

## 1. Instale o Git e o Flutter

**Windows**

1. Instale o [Git para Windows](https://git-scm.com/install/windows).
2. Baixe o Flutter SDK estável para Windows e extraia para uma pasta, por exemplo `C:\dev\flutter`. Use uma versão que inclua Dart 3.14 ou superior dentro da série 3. [Instalação manual do Flutter](https://docs.flutter.dev/install/manual)
3. Nas **Variáveis de Ambiente** do Windows, adicione `C:\dev\flutter\bin` ao `Path` do seu usuário. Use o caminho da pasta onde você extraiu o SDK. [Como configurar o PATH](https://docs.flutter.dev/install/add-to-path)

**Linux**

1. Instale o Git e os pacotes necessários ao Flutter. No Ubuntu ou Debian, rode:

   ```bash
   sudo apt update
   sudo apt install git curl unzip xz-utils zip libglu1-mesa
   ```

2. Baixe o Flutter SDK estável para Linux e extraia o arquivo na sua pasta pessoal, de modo que a pasta do SDK fique em `~/flutter`. Use uma versão que inclua Dart 3.14 ou superior dentro da série 3. [Instalação manual do Flutter](https://docs.flutter.dev/install/manual)
3. Se usa Bash, adicione a linha abaixo ao final de `~/.bashrc`. Ajuste o caminho se você extraiu o Flutter em outro local. [Como configurar o PATH](https://docs.flutter.dev/install/add-to-path)

   ```bash
   export PATH="$HOME/flutter/bin:$PATH"
   ```

Nos dois sistemas, feche e abra o terminal e confira a instalação:

```bash
git --version
flutter --version
dart --version
```

## 2. Clone o repositório

No terminal, rode:

```bash
git clone https://github.com/MilliMoraes/tennis-court.git
cd tennis-court
```

## 3. Instale e prepare o PostgreSQL

**Windows**

1. Instale o PostgreSQL com o pgAdmin. Durante a instalação, mantenha a porta `5432` e defina a senha do usuário `postgres`. [Instalador do PostgreSQL para Windows](https://www.postgresql.org/download/windows/)
2. Abra o pgAdmin, conecte-se ao servidor local e crie um banco chamado `acecourt` em **Databases → Create → Database**.
3. Selecione o banco `acecourt` e abra o **Query Tool**. Abra e execute cada arquivo inteiro, nesta ordem:

   1. [`01_modelagem.sql`](banco/01_modelagem.sql)
   2. [`02_trava_anti_duplicidade.sql`](banco/02_trava_anti_duplicidade.sql)
   3. [`03_portal.sql`](banco/03_portal.sql)
   4. [`04_whatsapp_simulado.sql`](banco/04_whatsapp_simulado.sql)
   5. [`05_clientes.sql`](banco/05_clientes.sql)

   Se o banco já está configurado, execute as migrações pendentes dessa lista.

**Linux**

No Ubuntu ou Debian, instale o PostgreSQL e inicie o serviço. Para outras distribuições, siga a instalação indicada para o seu sistema. [PostgreSQL para Linux](https://www.postgresql.org/download/linux/)

```bash
sudo apt install postgresql postgresql-contrib
sudo systemctl start postgresql
```

Na raiz do repositório, rode os comandos abaixo. O primeiro pede a senha que a API vai usar para se conectar ao banco.

```bash
sudo -u postgres psql -c '\password postgres'
sudo -u postgres createdb acecourt
cat banco/01_modelagem.sql banco/02_trava_anti_duplicidade.sql banco/03_portal.sql banco/04_whatsapp_simulado.sql banco/05_clientes.sql | sudo -u postgres psql -X -v ON_ERROR_STOP=1 -d acecourt
```

## 4. Inicie a API

Na raiz do repositório, execute os comandos do seu sistema. Digite a senha do usuário `postgres` quando o terminal pedir.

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

Deixe esse terminal aberto. Para conferir a API, abra [`http://127.0.0.1:8080/health`](http://127.0.0.1:8080/health) e verifique se aparece `{"ok":true}`.

## 5. Abra o aplicativo

Abra outro terminal na raiz do repositório e rode:

```bash
cd acecourt_web
flutter pub get
flutter run -d web-server
```

Abra no navegador de sua preferência o endereço exibido no terminal.
