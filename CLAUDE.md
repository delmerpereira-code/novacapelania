# Instruções para o Claude

- Leia o `README.md` primeiro (status, onde está cada coisa, o que falta). O
  porquê das decisões está em `HISTORICO.md`.
- Responda em português do Brasil, em linguagem simples.
- A branch de trabalho e publicação é `capelania`, não `main`. O que entra nela
  vai ao ar.
- Não existe banco de testes: `npm run dev` e `scripts/browser-test-*` usam o
  banco real. Não rode scripts que gravam sem autorização.
- Repositório público, e `docs/` é o site: nunca grave senhas, chaves ou dados
  pessoais.
- Migration já aplicada não se edita; crie a próxima da sequência.
- Ao mudar um `.js` de `docs/`, troque o `?v=` (data) em `docs/index.html`.
- Ao terminar, atualize "Status" e "O que falta" no `README.md`.
