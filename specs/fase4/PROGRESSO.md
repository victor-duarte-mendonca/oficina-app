# Progresso da Fase 4

> Fonte única do estado da Fase 4. Ler no início da sessão; atualizar ao fim de cada spec concluída.
> Plano e rastreabilidade requisito → spec: [`00-visao-geral.md`](00-visao-geral.md). O estado da Fase 3 continua em
> [`../PROGRESSO.md`](../PROGRESSO.md).
> Última atualização: **2026-11-24** (sessão 12e — Billing e Execution publicados; #37 e #38 mergeados).

## Estado por spec

Legenda: ✅ concluída e testada · 🟡 parte do OS concluída, falta outro serviço ou AWS · ⬜ não iniciada.

| Spec | Tema | Estado | O que falta |
|---|---|---|---|
| 01 | Fronteiras e propriedade de dados | 🟡 | criar os 2 repositórios (usuário); ArchUnit nos 3 serviços |
| 02 | SQL × NoSQL | 🟡 | **OS: V7 ✅**; RDS do Billing e DynamoDB do Execution (F3/F4 + F2) |
| 03 | Mensageria e contratos | 🟡 | **OS: contratos, outbox, inbox, relay, consumidor ✅**; lado Billing/Execution; filas reais (F2); continuar o trace no consumo (spec 13) |
| 04 | Saga orquestrada | 🟡 | **orquestrador, compensações, timeouts e órfãos ✅ (S1, S2, S5–S11 em unidade; S1, S6, S8, cancelamento e timeout em integração)**; S9 (pod morto) na sessão AWS; README |
| 05 | Billing + Stripe | 🟢 | **código, 154 testes, Docker, K8s, CI ✅ em `../oficina-billing-service` (`homolog`); adapter Stripe + estorno pendente + `scripts/e2e-stripe.ps1` mergeados; E2E local com a Stripe real passou (Pix, webhook, estorno)**; falta: URL do webhook no deploy (S3), chave/endpoint de `prod`, RDS (D3) |
| 06 | Execution Service | 🟡 | **código, testes (66; 97,3%/84,9%), Docker, K8s, CI ✅ em [`oficina-execution-service`](https://github.com/victor-duarte-mendonca/oficina-execution-service)**; rulesets (usuário); deploy com a infra da spec 12 |
| 07 | Refatoração do OS | 🟡 | **Strategy de fluxo, transições da Saga, histórico, rotas de Saga, 410 ✅**; `sagaState` público; Postman; V8 |
| 08 | Testes e cobertura | 🟡 | **OS: gate BUNDLE (80% linhas / 70% ramos) ✅ — 94,0% / 79,6%**; Billing/Execution; ArchUnit |
| 09 | BDD | 🟡 | **OS: Cucumber S1, S2, S5, S6, S7 ✅ (5 cenários, 74 passos, reprova o build)**; BDD de serviço no Billing/Execution; ponta a ponta com os 3 serviços |
| 10 | SonarCloud | ⬜ | **organização e `SONAR_TOKEN` (usuário)** |
| 11 | CI/CD por serviço | ⬜ | pipelines dos repos novos; checks novos no ruleset |
| 12 | Infra (SQS, DynamoDB, RDS, gateway, IMDS) | ⬜ | Terraform; spike de capacidade do nó; **sessão AWS (usuário)** |
| 13 | Observabilidade distribuída | 🟡 | **métricas da Saga e `traceparent`/`correlationId` no envelope ✅**; extração no consumo, dashboards, alertas, dívida E7 |
| 14 | Documentação e entregáveis | ⬜ | READMEs, diagramas, Postman, PDF (usuário), vídeo (usuário) |

## Checklist do que foi entregue (sessão 12, branch `feature/f4-os-saga`)

**Spec 03 — contratos**
- ✅ `contracts/`: envelope + 3 catálogos por produtor (JSON Schema 2020-12) + exemplos válidos de todos os 20 eventos + 6 inválidos
- ✅ `ContractSchemaTest` (consumidor): todo exemplo valida no schema **e** é decodificado/traduzido pelo OS; o catálogo inteiro tem tradutor
- ✅ `SagaCommandContractTest` (produtor): os 6 comandos + `DiagnosisStarted`, gerados pelo código real, validam no schema; sem CPF no fio
- ✅ **Bug real achado pelo teste:** comando de Saga sem `sagaId` passava no schema (`properties` não exige presença) → `required` adicionado

**Spec 02/07 — OS**
- ✅ V7 aplicada em PostgreSQL 16 real: status `AWAITING_PAYMENT`/`AWAITING_EXECUTION`, `queued_for_execution_at`, `work_order_status_history`
  (com backfill), `saga_instance` (índice único parcial = 1 Saga viva por OS), `saga_step_log`, `outbox`, `inbox`
- ✅ `WorkOrder`: `submitForBudget`, `revertToDiagnosis`, `awaitPayment`, `queueForExecution`, `startExecution` (só aceitam a origem correta)
- ✅ Strategy `ApprovalWorkflow` (Fase 3 × Saga) por `APP_SAGA_ENABLED` (desligada por padrão; ConfigMap atualizado, `kubectl kustomize` ok)
- ✅ Rotas: `GET /admin/work-orders/{id}/history`, `GET /me/work-orders/{id}/history` (404 para OS alheia, sem nome de funcionário),
  `GET /admin/work-orders/{id}/saga`, `GET /admin/sagas/{id}`, `POST /admin/sagas/{id}/retry-compensation` (ADMIN); 410 em `approve`/`reject`/`complete`
- ✅ Matriz RBAC: +5 rotas × 4 papéis

**Spec 04 — Saga**
- ✅ Domínio puro com **State pattern** (um handler por estado), pilha de compensações (LIFO), `SagaPolicy`/relógio injetados
- ✅ `WorkOrderSagaTest` (43 casos): cada linha da tabela §4 em sucesso/falha/timeout, compensação parada e retomada, cancelamento manual, órfãos
- ✅ `SagaFlowIntegrationTest` (7): caminho feliz até `FINISHED`; falha na execução → estorno → anulação → `CANCELLED` com estoque devolvido;
  mensagem duplicada; cancelamento manual com Saga ativa; 410; timeout pelo job; resposta desconhecida
- ✅ `SqsMessageTransportTest` contra **LocalStack**: FIFO, grupo por OS, deduplicação pelo `messageId`, confirmação apaga

**Suíte:** `mvn verify` **590 testes verdes** (eram 431), gate por pacote + BUNDLE atendidos.

## Checklist da sessão 12b (branch `feature/f4-bdd-saga`, PR #37 para `homolog`)

**Spec 09 — BDD**
- ✅ `features/saga/ciclo-da-ordem-de-servico.feature` (pt-BR): S1 fluxo completo, S2 recusa, S5 Pix esgotado, S6 falha com estorno, S7 estorno recusado → intervenção
- ✅ Cucumber 7.34.7 rodando dentro do `@QuarkusTest` (`SagaBddTest`): aplicação, PostgreSQL e perfil reais; Billing/Execution simulados pelo contrato
- ✅ Prova negativa: passo indefinido e expectativa errada reprovam o `mvn verify`
- ✅ Fixture `SagaScenario` compartilhado com o `SagaFlowIntegrationTest` (sem duplicação de montagem)
- ✅ README: seção "BDD — ciclo da OS na Saga" (como rodar e onde está o relatório)
- ✅ `mvn verify`: **591 testes** (o BDD conta 1, com 5 cenários), cobertura do módulo 94,1% linhas / 79,8% ramos

## Checklist da sessão 12c (repositório local `../oficina-execution-service`, branch `main`)

**Spec 06 — Execution Service**
- ✅ Domínio `ExecutionTask` (DIAGNOSIS/REPAIR; QUEUED → IN_PROGRESS → FINISHED/FAILED; CANCELLED), comandos da Saga idempotentes
- ✅ Strategy por comando + Unit of Work atômico no DynamoDB (tarefa com versão, notas, outbox, inbox numa `TransactWriteItems`)
- ✅ SQS: consumidor que só confirma após gravar; relay do outbox (GSI2 esparso) que para na primeira falha
- ✅ API `/admin/executions` (ADMIN/MECHANIC), filtro `X-Gateway-Key`, correlação, erros sem stacktrace
- ✅ Testes: domínio, casos de uso (memória), contrato (produtor e consumidor), **LocalStack DynamoDB + SQS**, API com JWT real
- ✅ `mvn verify`: 66 testes, **97,3% linhas / 84,9% ramos** (o gate reprovou em 65% de ramos antes dos testes de filtro/payload)
- ✅ `Dockerfile`, `k8s/` (kustomize hml/prod ok), `ci.yml` (actionlint e shellcheck ok), `docker-compose.yml` com LocalStack, README
- ✅ Repositório [`oficina-execution-service`](https://github.com/victor-duarte-mendonca/oficina-execution-service) criado pelo usuário;
  `main` e `homolog` publicadas (2026-11-23)
- ⬜ Rulesets de `main`/`homolog` e Environments — **usuário** (como na E0 da Fase 3)

## Checklist da sessão 12d (repositório local `../oficina-billing-service`, branch `main`)

**Spec 05 — Billing Service**
- ✅ Domínio `Budget` (SENT → APPROVED/REJECTED/EXPIRED → VOIDED; decisão idempotente; token em hash, tempo constante) e
  `Payment` (REQUESTED → PENDING → APPROVED/REJECTED/EXPIRED; FAILED; REFUND_PENDING → REFUNDED/REFUND_FAILED; órfão tardio)
- ✅ Strategy por comando; chave de idempotência gravada antes do provedor; chamada HTTP fora de transação
- ✅ PostgreSQL (Flyway V1): índices únicos parciais — **teste de concorrência com 2 transações: só 1 pagamento ativo**
- ✅ `PaymentGatewayPort` (rascunho com Mercado Pago, a ser trocado pela Stripe): Mercado Pago (Payments API, retry + circuit breaker, timeouts 3 s/10 s) e simulado (dev/hml/testes)
- ✅ Webhook: 16 KB, assinatura (fail closed), só o `data.id`, reconsulta, desconhecido = 200 — corpo adulterado não muda nada
- ✅ Reconciliação (Pix pendente > 2 min; prazo vencido; pedido sem resposta > 5 min) e expiração de orçamento (`SKIP LOCKED`)
- ✅ API: link do e-mail (404 igual para token errado e OS inexistente), área do cliente, atendimento, Pix do cliente, simulação
- ✅ `mvn verify`: **138 testes, 94,7% linhas / 85,3% ramos**; actionlint, shellcheck, kustomize e gitleaks ok
- ✅ Smoke `docker compose` (perfil prod): fila → `BudgetGenerated` → aprovação pelo link → `PaymentRequested`
- ✅ Repositório [`oficina-billing-service`](https://github.com/victor-duarte-mendonca/oficina-billing-service) publicado (`main` e `homolog`, 2026-11-24), ruleset igual ao dos demais
- ✅ OS: com a Saga ligada, o e-mail de orçamento é só o do Billing (correção no PR #38)

## Não testado por depender de AWS ou de credenciais

- **Stripe (modo de teste)** (conta com Pix ativo + credenciais do usuário; adapter ainda não escrito): criação do Pix, webhook assinado de verdade, Pix expirado (S5),
  aprovação de teste (V4), estorno real. O adapter foi testado contra respostas no formato da documentação.

- SQS **real** na conta Academy (só LocalStack) e a permissão do `LabRole` para SQS — sessão AWS (spec 12).
- Credenciais dos pods via IMDS (`hop_limit`, ADR 0022) — não implementado ainda; exige o cluster.
- `traceparent` com tracing ligado (o SDK OTel fica desligado em teste; o envelope grava `null`) — New Relic na sessão AWS.

## Decisões tomadas nesta sessão (registradas nas specs/ADRs)

- **D2 = SQS** e **D4 = nomes padrão** assumidos (o usuário não se opôs).
- **D1 (2026-11-27):** grupo de 1 pessoa (só o usuário); **entrega em 2027-01-19**.
- **D3 (2026-11-27):** o Billing tem **instância RDS própria** (o Terraform não cria database dentro de RDS privado), com as mesmas credenciais da Fase 3 (débito aceito). Custo ≈ US$0,016/h.
- SDK AWS v2 direto em vez da extensão Quarkiverse (ADR 0020, spec 03 §5).
- `send-for-approval` continua síncrono (OS vai na hora para `AWAITING_APPROVAL`); fluxo legado detectado pela ausência de Saga (spec 07 §3/§5).
- Colunas explícitas em `saga_instance` no lugar de `context` JSONB (spec 02 §2).

## Próximo passo

> Lição (2026-11-24): ruleset aplicado num repositório **vazio** bloqueia a criação de `main`/`homolog` (os checks obrigatórios
> valem na criação). Criar as branches antes do ruleset, ou desativá-lo durante o primeiro push.

> Stripe fechada em 2026-11-27: SSM de hml e prod (`stripe_api_key`, `stripe_webhook_secret`) validados por prefixo/tamanho;
> endpoints recriados com `2026-11-18.endive` (hml `we_1UgP1nPktTZwDP3dJghStUP9`, prod `we_1UgOTqPktTZwDP3d7Po0rh6r`; o antigo
> `we_1Ug1ne…` foi apagado); `Stripe-Version` fixada no adapter (`oficina-billing-service#5`, mergeado); E2E repetido e passou.

### Estado ao fim da sessão 13 (2026-11-27)

- **Spec 11 (CI/CD) feita:** `deploy.yml` independente no Billing (`#6`, mergeado) e no Execution (`#1`, mergeado): image + Trivy → deploy
  (kustomize pelo túnel SSM) → rollout com rollback → smoke; sob demanda (sem stack/sessão: passa verde com aviso). Billing ainda
  reaponta o webhook da Stripe (`scripts/update-stripe-webhook.sh` + workflow `stripe-webhook-url.yml`, S3). O deploy do OS ganhou o
  interruptor da Saga (`oficina-app#45`): só liga com a **variável do environment `APP_SAGA_ENABLED=true`** e as 3 filas no SSM.
  READMEs de pipeline: `oficina-billing-service#7`, `oficina-execution-service#2`. Environments `homologacao`/`producao` criados nos
  dois repositórios novos (branch `homolog`/`main`, `producao` com o usuário como aprovador); variável `STRIPE_WEBHOOK_ENDPOINT_ID`
  no Billing; secrets `DB_USERNAME`/`DB_PASSWORD`/`APP_GATEWAY_KEY` gravados pelo usuário (mesmos valores da Fase 3 — débito aceito:
  o Billing acessa o banco com o usuário do OS). `AWS_*` são **org secrets** visíveis aos 6 repositórios.
- **Spec 12 (Terraform) escrita, em PR, NÃO aplicada** (`terraform fmt`/`validate` limpos; sem `plan` na AWS):
  - `oficina-infra-k8s#15`: ECR `billing`/`execution`, 3 filas SQS FIFO + DLQ (`maxReceiveCount` 5, retenção 4/14 dias, SSE), SSM
    `ecr_billing_url`, `ecr_execution_url`, `sqs/{billing_commands,execution_commands,os_replies}_url` (+ `_dlq_url`), IMDS
    `hop_limit=2` (ADR 0022), **hml em `t3.medium`**.
  - `oficina-infra-database#6`: RDS do Billing em **instância própria** (o Terraform não cria database dentro de RDS privado; mesmo SG,
    parameter group/TLS e credenciais do RDS do OS), tabela DynamoDB do Execution (`pk`/`sk`, `gsi1`, `gsi2`, TTL `ttl`), SSM
    `billing/db_endpoint|db_port|db_name` e `execution/dynamodb_table`.
  - `oficina-auth-lambda#20`: `POST /webhooks/stripe` (20 rps, burst 40) e `POST /public/{proxy+}` (10 rps, burst 20), sem authorizer.
  - **Cuidado:** merge em `homolog` de infra-k8s/infra-database dispara `apply` de hml (o workflow não tem filtro de paths).
- **Ainda falta da spec 12:** NetworkPolicy que libera o IMDS só aos 3 serviços (§6) e o teste do pod avulso, spike de memória do
  nó (`kubectl top`), `set-aws-session-secrets.sh` listar os 6 repositórios (hoje 4; enquanto isso use o `gh secret set --org ...
  --repos` com os 6), runbook da Fase 4.

### Sessão 14 (2026-11-29) — hml subiu inteira (infra, 3 serviços, gateway) e foi destruída; falta a VALIDAÇÃO da spec 12 §8

> **Atualização de fim de sessão:** o `auth-lambda#20` (rotas do gateway) foi mergeado e aplicado; o `billing#10` (smoke test) foi
> mergeado e o deploy do Billing passou até o passo do webhook; o `destroy` foi feito nos 3 repositórios e a varredura de órfãos
> voltou vazia (só ficaram os 4 parâmetros `/oficina/{hml,prod}/stripe_*` do SSM, de propósito, e o bucket do state). O texto de
> "Pendente" abaixo reflete o meio da sessão; o que realmente falta é a validação e o que está em "Próxima sessão".

- **Feito em hml:** `infra-k8s#15` e `infra-database#6` mergeados e aplicados; Sonar (`quality`) verde em PR nos 3 serviços
  (`#47`, `billing#8`, `execution#3`) e `quality` sem esperar o gate no push em `homolog` (`#48`, `billing#9`, `execution#4`: o plano
  gratuito do SonarCloud só expõe o gate para `main` e PR); deploys do OS, Execution e Billing concluídos.
- **Lições:** (1) o job `image` dos deploys não declara `environment:` e lê secrets de **organização**: `AWS_*` precisam estar nos dois
  níveis (`scripts/aws-secrets.ps1` grava ambos); (2) os secrets do app em `homologacao` (`DB_*`, `LAMBDA_RO_PASSWORD`, seed,
  `JWT_PRIVATE_KEY_PEM`) não existiam — `scripts/app-secrets-hml.ps1`; (3) `DB_PASSWORD` precisa ser **igual** no `infra-database`, no
  Billing e no app (16+ caracteres, sem `/ @ " espaço`; `scripts/db-password-hml.ps1` grava nos 3) e trocar o secret só vale depois de
  rodar o workflow Terraform do `infra-database` (a senha do RDS só muda no `apply`); (4) Billing/Execution não têm `deploy.yml` na
  `main`, então não há botão *Run workflow*: `gh workflow run deploy.yml --ref homolog --repo ...`; (5) túnel SSM do deploy às vezes não
  responde em 60 s: `gh run rerun --failed`.
- **Pendente:** `billing#10` (smoke test chamava `/admin/payments`, rota inexistente → 404) — o usuário mergeia; `auth-lambda#20`
  (rotas do gateway) e `stripe-webhook-url.yml` não foram aplicados; **validação da spec 12 §8 não feita** (filas/DLQ, IMDS, Saga E2E,
  throttling, 403 no EIP). Ambiente de hml destruído ao fim da sessão (confirmar a varredura de órfãos).
- **Lições extras (gateway):** o deploy do `auth-lambda` em hml exige `LAMBDA_RO_PASSWORD` (igual ao do app), `JWT_PRIVATE_KEY_PEM` (a
  mesma chave do app) e `APP_GATEWAY_KEY` (o mesmo valor do app, header `X-Gateway-Key`); em hml o app subiu **sem** `APP_GATEWAY_KEY`
  (filtro desligado), então hml/prod ficam coerentes só se os 4 repositórios receberem o mesmo valor — `scripts/gateway-secrets-hml.ps1`
  (aleatório, igual em auth-lambda/app/billing/execution + a chave JWT no auth-lambda) e **um novo deploy** de OS/Billing/Execution.
  `stripe-webhook-url.yml` só tem `workflow_dispatch` e nunca rodou, então o `gh workflow run` dá 404 ("not found on the default
  branch"): o passo final do **deploy do Billing** já aponta o webhook ao gateway, e a URL muda a cada sessão do Academy.
  `quality` pode falhar com HTTP 429 do Maven Central: `gh run rerun --failed`.
- **Pendente (nada disso foi feito na AWS):** validação da spec 12 §8 (memória do nó, mensagem atravessando cada fila e DLQ, pod com
  `SendMessage` e pod avulso sem IMDS, **Saga E2E com a Stripe real** com `APP_SAGA_ENABLED=true`, throttling, 403 direto no EIP).
  Fora da AWS: marcar `quality` como check obrigatório nos 3 ruleset, Quality Gate customizado (spec 10 §3), revisar achados do Sonar
  (`infra-k8s` E, `infra-database` C), badges e `docs/qualidade.md`; D1 (prazo/grupo) e D3 (RDS do Billing) abertas.
- **Próxima sessão (ordem, ~25 min para subir):**
  1. Usuário: `scripts/aws-secrets.ps1` (só os `AWS_*` expiram; `DB_*`, seed, `JWT_PRIVATE_KEY_PEM`, `LAMBDA_RO_PASSWORD` e `APP_GATEWAY_KEY`
     permanecem; se rodar `db-password-hml.ps1` de novo, **reaplicar o `infra-database`** antes de qualquer deploy).
  2. Subir `infra-k8s` e depois `infra-database` (*Run workflow* `homolog`, workspace `hml`, `confirm` vazio); esperar cada `apply`.
  3. `scripts/gateway-secrets-hml.ps1` **antes** dos deploys (liga o filtro do gateway nos serviços).
  4. Deploys na ordem: OS (`oficina-app`, botão) → Billing e Execution (`gh workflow run deploy.yml --ref homolog --repo ...`, em paralelo).
  5. `auth-lambda` (*Run workflow* `homolog`); o webhook da Stripe é apontado pelo deploy do Billing (ou o `stripe-webhook-url.yml`
     depois de registrado).
  6. Validar a spec 12 §8 e, só no fim, `destroy` (auth-lambda → infra-database → infra-k8s) e varredura de órfãos.
  Tempo do Lab: ~78 min estimados para subir + validar + destruir; começar o `destroy` com 30 min sobrando.

### Sessao 15 (2026-12-01) - hml validado ponta a ponta (Saga com a Stripe real)

- **Feito:** `infra-k8s` -> `infra-database` -> deploys OS/Billing/Execution -> `auth-lambda` aplicados em hml; webhook da Stripe apontado ao gateway
  (reexecutar o deploy do Billing depois do gateway existir, pois `stripe-webhook-url.yml` nao aparece fora da `main`). Saga ligada (`APP_SAGA_ENABLED=true`).
- **E2E `scripts/e2e-saga-hml.ps1` passou:** login -> OS -> orcamento (Billing) -> aprovacao -> Pix real -> webhook pelo gateway -> Execution -> `COMPLETED` -> historico.
- **Spec 12 §8:** memoria do no 58% (42% livre); mensagem invalida cai na DLQ (billing e execution, 5 tentativas); throttling 429 no smoke do gateway;
  pod avulso sem egress/IMDS **depois de ~20 s** (kube-router leva alguns segundos para aplicar a policy a pod novo: janela documentada).
- **Achados corrigidos (`#51`):** NetworkPolicy do OS sem egress ao IMDS (SQS da Saga falhava com `Unable to load credentials`) e falta de `default-deny-egress` em `oficina`.
- **Achados em aberto:** (1) o deploy do OS atualiza o Secret mas nao reinicia o pod (`kubectl rollout restart` manual para ligar a Saga); (2) 403 com JWT sem
  `X-Gateway-Key` direto no EIP nao testado (SG liberava so o `ALLOWED_CIDR` antigo); anonimo = 401 (ADR 0007); (3) pods no namespace `default` alcancam o IMDS.
- **Proxima sessao:** promover `homolog` -> `main` nos 3 servicos, subir hml para o video (semana de 2026-12-07), documentacao e PDF; prazo 2027-01-19 (individual).

### Primeira coisa da próxima sessão (criar os recursos na AWS e validar)

1. Usuário: abrir o lab e gravar os `AWS_*` (comando com os 6 repositórios, lendo de `~/.aws`).
2. Ler o `plan` que a CI mostrou nos PRs `infra-k8s#15` e `infra-database#6` (esperado: +2 ECR, +6 filas, +8 SSM; EC2 alterada
   **in-place** só no `hop_limit`/tipo — em hml o tipo muda para `t3.medium`, o que **recria/para a instância**: aceitável com a stack
   fora do ar). Mergear na ordem: **infra-k8s → infra-database** (cada merge dispara o `apply` de hml; o lab precisa estar ativo).
3. Deploy do OS (`oficina-app`, workflow *Run workflow* em `homolog`), depois Billing e Execution. Mergear `auth-lambda#20` e aplicar
   (rotas) por último; rodar o workflow `stripe-webhook-url.yml` (hml) para apontar o endpoint da Stripe ao gateway.
4. Validar (spec 12 §8): memória do nó, mensagem atravessando cada fila e DLQ, pod de serviço com `SendMessage` e pod avulso sem
   IMDS, E2E da Saga com a Stripe real (ligar `APP_SAGA_ENABLED=true` no environment do OS), throttling e 403 direto no EIP.
5. **Ao fim: `destroy`** (ordem auth-lambda → infra-database → infra-k8s) e varredura de órfãos (`list-queues`, `list-tables`,
   `describe-db-instances`, ECRs).
6. **Spec 10 (Sonar) — feita em 2026-11-27, em PR:** `SONAR_TOKEN` (org secret) e os 6 projetos importados no SonarCloud (chaves
   `victor-duarte-mendonca_<repo>`) e ruleset do Billing reativado (feitos pelo usuário). Job `quality` no `ci.yml`
   (`oficina-app#47`, `oficina-billing-service#8`, `oficina-execution-service#3`): `mvn verify` + `sonar-maven-plugin` com o XML do
   JaCoCo e `sonar.qualitygate.wait=true`. **Para o job passar o usuário precisa, em cada um dos 3 projetos no SonarCloud:**
   Administration → Analysis Method → **desligar a Automatic Analysis** (hoje "Quality Gate: Not computed" e cobertura vazia vêm
   dela). Depois do primeiro verde: marcar `quality` como check obrigatório no ruleset, criar o Quality Gate customizado da spec 10 §3
   (cobertura ≥ 80%, duplicação ≤ 3%, ratings A), badges nos READMEs e `docs/qualidade.md`. Achados do primeiro scan automático (revisar
   no dia): `oficina-app` Security E (1), `oficina-infra-k8s` Security E (14), `oficina-infra-database` Security C (9), Billing
   Reliability C (1); infra costuma ser Terraform/hotspots de rede, conferir se são aceitáveis para laboratório e documentar.

## Desafios e lições da sessão de 2026-11-26 (Mercado Pago → Stripe, sessões 12f–12h)

| Desafio | Causa | Como superamos / regra daqui em diante |
|---|---|---|
| Mercado Pago sem autenticação | credenciais do sandbox não funcionaram | Troca para a Stripe **só no adapter** (a porta `PaymentGatewayPort` isolou o domínio): ADR 0023, spec 05 §4–§6, `StripeApi`/`StripePaymentGateway`/`StripeSignature`, Flyway V2; Mercado Pago removido |
| Pix "habilitado" no Dashboard mas `capabilities.pix_payments=inactive` | em sandbox o campo da conta não reflete o que a API aceita | A prova é um PaymentIntent real (Stripe CLI), não o campo `capabilities` (S1, S2 resolvidos) |
| MCP da Stripe não cria PaymentIntent | só expõe leituras desse recurso | Escrever com o **Stripe CLI** (`stripe payment_intents create`, `stripe refunds create`); ler/validar pelo MCP |
| `payment_method_types` recusado e `return_url` exigido | a API só aceita métodos dinâmicos (Dashboard) | `automatic_payment_methods[enabled]=true` + `allow_redirects=never` + `payment_method_data[type]=pix`. `stripe trigger payment_intent.succeeded` quebra pelo mesmo motivo: gerar evento com `pm_card_visa` |
| Estorno de Pix nasce `pending` | o adapter tratava qualquer 2xx como estorno concluído | `RefundOutcome` na porta; `findRefund` (`GET /v1/refunds?payment_intent=`); `REFUND_PENDING` só conclui por `refund.updated`/reconciliação de 60 s; falha vira `PaymentRefundFailed` |
| Webhook "invisível" na primeira execução | `stripe listen` morreu com `Permission denied`: o Stripe CLI lê a variável `STRIPE_API_KEY` como a chave **dele** e recebeu a chave restrita do Billing | A chave do Billing vai ao compose como `BILLING_STRIPE_API_KEY`; o script limpa `STRIPE_API_KEY`. **Nunca exportar chave do Billing com o nome `STRIPE_API_KEY`** |
| Chave de API vazou em print/histórico | o usuário colou a chave dentro de `Read-Host "…"` (o texto entre aspas é só o prompt) | Padrão seguro: o script pede a chave com `Read-Host -AsSecureString` (usuário só cola no prompt). Chave exposta = **rolar** (Dashboard → *Alternar chave*) + `Clear-History` + apagar `(Get-PSReadLineOption).HistorySavePath`. Nunca repetir o valor |
| SSM com valor errado | `put-parameter --value (Get-Clipboard)` gravou o texto de um comando (a área de transferência mudou) | Validar o prefixo (`rk_test_`) antes de gravar e conferir só prefixo+tamanho. **Resolvido em 2026-11-26: o usuário regravou `/oficina/hml/stripe_api_key` com a chave nova e os comandos funcionaram** |
| `.ps1` quebrando no PowerShell 5.1 | acentos sem BOM, stderr de programa nativo vira erro fatal, `try` não é expressão | Script só em ASCII; `$ErrorActionPreference="Continue"` + `Step`/`throw`; `2>&1` e regex tolerantes à codificação |
| Código de aprovação não achado no log | log do mailer em JSON, console com acentos trocados e logs de execuções anteriores | Filtrar pela OS do run e usar `C.{1,3}digo de autoriza.{1,6}o:` |
| Edição por script desfez regex | `perl -pi` dentro de aspas duplas transforma `\w` em `w`; arquivos do Windows com CRLF e LF misturados | Conferir o resultado do `perl`; `sed -i 's/\r$//'` antes de editar multilinha; preferir a ferramenta Edit |
| Commits depois do merge não entraram na `homolog` | o PR já tinha sido mergeado quando continuei na mesma branch | Depois de um merge, abrir branch nova a partir de `origin/homolog` (ou cherry-pick) e conferir `gh pr view` antes de dizer que um PR está aberto |
| Docker Desktop parado | — | `Start-Process "C:\Program Files\Docker\Docker\Docker Desktop.exe"` e esperar `docker version`; projeto Compose próprio, `stop` (nunca `down -v`) |

Estado ao fim da sessão: **E2E local com a Stripe real passou** (`oficina-billing-service/scripts/e2e-stripe.ps1`:
orçamento → aprovação → Pix → *Simulate scan* → webhook `APPROVED` → estorno `REFUNDED`). Tudo mergeado em `homolog`
(`oficina-app#40–#42`, `oficina-billing-service#2–#4`); Billing com 154 testes. Ainda **não** feito: deploy do webhook no
Academy (S3), chave/endpoint de `prod`, specs 10–12.

## Histórico

| Sessão | Data | Feito |
|---|---|---|
| 11 | 2026-11-22 | specs 01–14, ADR 0022, PR #34 (docs) e #35 (fix do Docker no CI) |
| 12 | 2026-11-23 | OS Service da Fase 4: contratos, V7, Saga, outbox/inbox, histórico, rotas, 590 testes (PR #36) |
| 12b | 2026-11-23 | Spec 09: BDD da Saga em Cucumber (S1, S2, S5, S6, S7), 591 testes (PR #37; #36 mergeado) |
| 12c | 2026-11-23 | Spec 06: Execution Service completo em repositório local (DynamoDB, SQS, API, 66 testes, Docker, K8s, CI) |
| 12d | 2026-11-23 | Execution publicado no GitHub; spec 05: Billing Service em repositório local (PostgreSQL, Pix simulado + adapter MP, webhook, 138 testes) |
| 12e | 2026-11-24 | PRs #37 e #38 mergeados; Billing publicado no GitHub (`main`/`homolog`), rulesets nos repos novos |
| 12f | 2026-11-26 | Mercado Pago -> Stripe (Pix, modo de teste): MCP validado (conta BR de teste acessivel, Pix inativo), ADR 0023, spec 05 §4-§6 reescritos, demais specs ajustadas |
| 12g | 2026-11-26 | Adapter Stripe no Billing (`oficina-billing-service#2`): gateway, assinatura, webhook, V2 `provider_payment_id`; 148 testes; Mercado Pago removido |
| 12h | 2026-11-26 | Pix testado no sandbox (pago via Simulate scan; estorno `pending` -> `succeeded`; webhook assinado 200). Correcao do estorno pendente e script e2e (`oficina-billing-service#3`, 154 testes)  E2E local com a Stripe real (`scripts/e2e-stripe.ps1`): orçamento, aprovação, Pix, Simulate scan, webhook `APPROVED`, estorno `REFUNDED` -- tudo passou. |

| 12i | 2026-11-26 | Lições da troca para a Stripe documentadas (tabela de desafios acima); `CLAUDE.md` do workspace atualizado |
| 13 | 2026-11-27 | Stripe fechada (SSM, endpoints com versão fixada, `Stripe-Version`); spec 11 (deploys Billing/Execution, interruptor da Saga no OS, READMEs); spec 12 escrita em PR (ECR, SQS, RDS Billing, DynamoDB, rotas do gateway, hml em t3.medium), sem apply; org SonarCloud `victor-duarte-mendonca` |
| 14 | 2026-11-29 | hml subiu inteira e foi destruída (infra, OS/Billing/Execution, gateway); Sonar verde e sem esperar o gate em `homolog`; scripts de secrets; falta validar a spec 12 §8 |
| 15 | 2026-12-01 | hml validado ponta a ponta (E2E da Saga com Stripe real), spec 12 §8 quase toda, NetworkPolicy do OS (#51), `scripts/e2e-saga-hml.ps1` |

### Sessao 16 (2026-12-07) - observabilidade, documentacao e Sonar (sem AWS)

- PRs abertos para `homolog`: app #53 (trace no consumo + OTLP 4317), #54 (docs, OpenAPI, Postman, ADRs), #55 (hash fixo);
  billing #11, #12, #13; execution #5, #6; infra-k8s #16 (alertas, dashboard, alarmes DLQ, metricas em hml).
- **Achado:** a NetworkPolicy dos 3 servicos bloqueava o OTLP (4317) e Billing/Execution nao recebiam a licenca do New Relic.
- **Usuario:** secret `NEW_RELIC_LICENSE_KEY` em billing e execution; `soat-architecture` nos 2 repositorios novos.
- **Falta:** validar na AWS (traces, NRQL, alertas, colecao Postman), promover `homolog` -> `main`, roteiro do video e texto do PDF.
- Cortado (spec 00 secao 8): dashboards extras, gauges de outbox/saga travada; ArchUnit nao feito.

### Sessao 16b (2026-12-07) - preparacao de producao

- PRs: app #56, billing #14, execution #7 (ArchUnit, checksum do Secret, roteiro, texto do PDF, `docs/SUBIR-PROD.md`);
  promocao: auth-lambda #21, infra-database #7. `APP_SAGA_ENABLED=true` definido em `producao`.
- Promocao de app e infra-k8s: branch a partir de `main` com a arvore da `homolog` (`git read-tree -u --reset origin/homolog`),
  depois de mergear #56 e infra-k8s #16. Billing/Execution: PR direto `homolog` -> `main`.

### Sessao 16c (2026-12-07) - producao validada e destruida

- **Validado em `prod`:** E2E com a Stripe (Saga `COMPLETED`), orcamento recusado, falha na execucao com estorno (colecao Postman),
  traces dos 3 servicos e um trace atravessando a fila (OS -> Execution), dashboard da Saga com dados.
- **Ambiente destruido** (auth-lambda -> infra-database -> infra-k8s); varredura sem orfaos (ficam os 4 `stripe_*` no SSM e o bucket do state).
- **Licoes:** `DB_PASSWORD` do Billing deve ser igual ao do `infra-database` (`scripts/db-password-hml.ps1 -Ambiente producao`);
  a licenca do New Relic tem 40 caracteres (32 = chave errada); o `apply` do auth-lambda e pulado se a infra nao esta de pe
  (rodar de novo); a ruleset dos repos de infra nao pode exigir `quality`.
- **Para o video:** subir de novo por `docs/SUBIR-PROD.md` (secrets "uma vez so" ja gravados); amostragem de prod fica em 20% (decisao do usuario).
- **Nao validado:** alertas disparados de proposito, HPA sob carga, rollback automatico.
