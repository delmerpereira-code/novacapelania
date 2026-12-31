# Capelania NIB

Aplicativo do Ministério de Capelania da Nova Igreja Batista: cadastro dos
membros e equipes, registro das decisões feitas nas visitas a hospitais,
integração das pessoas alcançadas, presença, relatórios e crachá.

**Ficou um tempo sem mexer? Comece por aqui.** Este arquivo diz onde está cada
coisa, como religar o sistema e o que falta. Atualize-o sempre que algo mudar.

## Onde está cada coisa

| O quê | Onde |
|---|---|
| Site em uso | https://delmerpereira-code.github.io/novacapelania/ |
| Código | https://github.com/delmerpereira-code/novacapelania, branch **`capelania`** |
| Banco de dados | Supabase, projeto [`mujvhcodckoxbdxmhppx`](https://supabase.com/dashboard/project/mujvhcodckoxbdxmhppx) |
| Fotos | Cloudinary (o navegador envia direto para lá) |
| Conta do GitHub | `delmerpereira-code` |
| Sistema antigo | Google Sheets + Apps Script, repositório `capelania` (só para consulta) |

> **Atenção:** a branch `main` tem só um arquivo vazio de apresentação. Todo o
> sistema está na `capelania`, e é dela que o site é publicado.

Ficam **somente no computador de quem desenvolve**, porque nunca devem ir para
o GitHub (que é público):

- `.env`: as chaves do Supabase. Se for perdido, dá para refazer a partir de
  `.env.example` e do painel do Supabase.
- `data/`: as planilhas antigas em CSV, com dados pessoais. Guarde uma cópia em
  local privado.

## Status (31/12/2026)

- Última mudança no sistema: 21/07/2026, publicada com sucesso no mesmo dia.
- Todas as telas planejadas estão prontas: login, cadastro, equipes, decisões,
  integração, presença, resumo, relatórios, aniversários, fotos, crachá e
  mudança de senha.
- O banco ficou pausado de 24/10 a 31/12/2026, por falta de uso, e já foi
  religado: site, banco e funções de login respondem. Com ele pausado, o site
  abre, mas ninguém consegue entrar.

### O que falta

1. **Corrigir a virada de ano.** O sistema guarda o número da semana sem o ano:
   - a presença aceita um registro por pessoa e por número de semana, então quem
     registrou presença na semana 30 de 2026 será recusado na semana 30 de 2027;
   - os relatórios por semana somam semanas de mesmo número de anos diferentes;
   - em janeiro e fevereiro, Histórico e Presença não mostram as últimas semanas
     do ano anterior.
2. Resolver 4 vínculos entre membro e equipe que a importação não reconheceu,
   porque a equipe mudou de nome ou de horário.
3. Parte das integrações antigas importadas (582) está sem o nome do integrador.
   Os totais estão certos; o relatório por pessoa, não.

## O banco pausou. E agora?

O Supabase gratuito pausa o projeto quando ele passa cerca de uma semana quase
sem uso, e avisa por e-mail antes.
([regras do Supabase](https://supabase.com/docs/guides/platform/free-project-pausing))

1. Entre em https://supabase.com/dashboard com a conta dona do projeto.
2. Confira se o endereço do projeto contém `mujvhcodckoxbdxmhppx`. Se não
   contém, é outro projeto ou outra conta.
3. Clique em **Resume project** e espere terminar. Dados e configurações voltam
   como estavam.
4. Abra o site, entre com sua matrícula e veja se Cadastro e Decisões carregam.
5. Se o login falhar com o banco já ativo, confira em **Edge Functions** se
   `login`, `mudar-senha` e `criar-membro` aparecem.

**O prazo é de 1 ano após a pausa.** Depois disso não dá mais para restaurar
pelo painel. Para não pausar: uso regular durante a semana ou plano pago.

## Como o sistema funciona

```
Navegador (docs/)  ->  Supabase: banco Postgres + 3 Edge Functions
        \->  Cloudinary (fotos)
```

- Não há servidor próprio nem etapa de build: é HTML e JavaScript puro.
- O login é por matrícula e senha, conferido pela função `login`. Não usa o
  Supabase Auth.
- **Perfis:** membro usa Decisões, Integração, Aniversários, Crachá e presença.
  Líder também usa Cadastro, Equipes, Resumo e Relatórios.
- **Fechamento da semana:** todo domingo às 23h50 (Manaus) o banco arquiva as
  decisões já integradas e as que não pedem integração, guardando só a contagem,
  e apaga nome e telefone delas. Depois distribui as novas integrações entre os
  integradores. As que ainda estão pendentes continuam na fila. Com o banco
  pausado, isso não roda.

| Pasta ou arquivo | Conteúdo |
|---|---|
| `docs/` | O site. **Tudo aqui é público** |
| `docs/app.js` | Telas e comportamento |
| `docs/supabase-client.js` | Toda a conversa com o banco |
| `supabase/migrations/` | Estrutura do banco, em ordem (0001 a 0011) |
| `supabase/functions/` | Funções `login`, `mudar-senha` e `criar-membro` |
| `scripts/` | Importação, publicação de funções e testes |
| `HISTORICO.md` | Diário da migração: decisões, erros achados e motivos |

## Como fazer uma mudança

```bash
git clone -b capelania https://github.com/delmerpereira-code/novacapelania
cd novacapelania
npm install
npm run dev        # abre em http://localhost:8123
```

- **Publicar o site:** o que entra na branch `capelania` vai ao ar sozinho. Ao
  mudar um `.js`, troque o `?v=` (data) dele em `docs/index.html`, senão os
  celulares continuam com a versão antiga.
- **Mudar o banco:** crie um arquivo novo em `supabase/migrations/` (nunca edite
  um já aplicado) e rode `npm run migrate -- supabase/migrations/arquivo.sql`.
- **Publicar uma função:** `node scripts/deploy-function.mjs nome-da-funcao`.
  Este comando e o anterior precisam do `.env` preenchido.

> **Cuidado:** não existe banco de testes. O site local e os scripts
> `browser-test-*` usam o banco real, e vários deles gravam e apagam dados.

## Ao terminar cada sessão de trabalho

1. Atualize **Status** e **O que falta** neste arquivo.
2. Se tomou uma decisão importante, registre o motivo em `HISTORICO.md`.
3. Envie tudo para o GitHub. O que fica só no computador se perde.
4. O repositório é público: nada de senhas, chaves ou dados de pessoas.
