# Executar o Saldo no Windows

1. Inicie o serviço PostgreSQL 17 no computador.
2. Abra `INICIAR_NO_ANDROID.bat` para o emulador Pixel_6a ou `INICIAR_NO_CHROME.bat` para o navegador. A API inicia junto com o aplicativo.
3. Na primeira configuração, digite a senha do usuário postgres na janela local. O instalador cria o esquema saldo e uma conta limitada. As credenciais dessa conta ficam no perfil do Windows, em `%LOCALAPPDATA%/Saldo/postgres.json`.
4. Cadastre uma despesa. No pgAdmin, abra **Databases → postgres → Schemas → saldo → Tables → entries**, clique com o botão direito e escolha **View/Edit Data → All Rows**. Atualize a consulta para ver novos registros.

O banco começa vazio. Para trazer registros da versão anterior, restaure um backup JSON v2 em Configurações. A importação substitui o conteúdo atual do banco após confirmação. O terminal da API registra erros em `%LOCALAPPDATA%/Saldo/api.log`.
