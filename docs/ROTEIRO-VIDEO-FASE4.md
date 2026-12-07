# Roteiro do vídeo — Fase 4 (máximo 15 min)

## Antes de gravar

1. Produção no ar e validada ([`SUBIR-PROD.md`](SUBIR-PROD.md)).
2. Coleção `postman/Oficina-Fase4-Fluxo-OS` importada, com `gatewayUrl` e `adminPass` preenchidos; rodar a pasta 0.
3. Abas abertas: GitHub (Actions dos 3 serviços), New Relic (dashboard *Oficina — Saga* e *Distributed tracing*),
   Stripe (modo de teste), SonarCloud.
4. Rodar o caminho feliz uma vez antes, para os painéis já terem dados.
5. Não mostrar secrets, chaves nem a aba de variáveis do Postman.

## Roteiro

| Tempo | Assunto | O que mostrar |
|---|---|---|
| 0:00–2:00 | Arquitetura | diagrama de [`arquitetura-fase4.md`](arquitetura-fase4.md): 3 serviços, 3 bancos (SQL e NoSQL), filas, Stripe |
| 2:00–5:30 | Fluxo completo da OS | pasta 1 da coleção; autorizar o Pix na página da Stripe; histórico da OS |
| 5:30–9:00 | Saga e falhas | por que orquestrada; pasta 2 (orçamento recusado); pasta 3 (falha na execução com estorno); estorno no painel da Stripe |
| 9:00–12:00 | Deploy automatizado | um PR com checks (testes, cobertura, SonarCloud, imagem), `main` protegida, run do deploy com rollout e smoke test |
| 12:00–15:00 | Observabilidade | dashboard da Saga, trace atravessando a fila, filtro por `saga.id`, logs com `correlationId`, políticas de alerta |

O processamento do Pix e os deploys têm espera: grave em partes e corte os intervalos.
