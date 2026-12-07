# Arquitetura — Fase 4

Três microsserviços, cada um com repositório, pipeline e banco próprios. A Fase 3 (gateway, autenticação por CPF,
rede) continua descrita em [`arquitetura.md`](arquitetura.md). Decisões: [`adr/`](adr/README.md) 0018–0023.

## 1. Visão geral

```mermaid
flowchart LR
  CLI[Cliente / atendimento / mecânico] --> GW[API Gateway<br/>authorizer JWT]
  GW --> TRF[Traefik no k3s]
  STR[Stripe<br/>Pix, modo de teste] -- webhook assinado --> GW
  TRF --> OS[OS Service<br/>orquestrador da Saga]
  TRF --> BIL[Billing Service]
  TRF --> EXE[Execution Service]
  OS --> DBO[(RDS PostgreSQL<br/>OS)]
  BIL --> DBB[(RDS PostgreSQL<br/>Billing)]
  EXE --> DBE[(DynamoDB<br/>Execution)]
  OS -- comandos --> QB[[SQS FIFO billing-commands]] --> BIL
  OS -- comandos --> QE[[SQS FIFO execution-commands]] --> EXE
  BIL -- eventos --> QR[[SQS FIFO os-saga-replies]]
  EXE -- eventos --> QR
  QR --> OS
  BIL -- Pix, consulta, estorno --> STR
  OS & BIL & EXE -. OTLP, métricas, logs .-> NR[New Relic]
```

Cada fila tem uma DLQ (5 recebimentos). Publicação por *outbox* e consumo idempotente por *inbox* nos três serviços.

| Serviço | Responsabilidade | Banco | Por quê |
|---|---|---|---|
| [OS](https://github.com/victor-duarte-mendonca/oficina-app) | cadastros, ordem de serviço, estoque, histórico, Saga | PostgreSQL | relacional e transacional; o estado da Saga muda na mesma transação da OS |
| [Billing](https://github.com/victor-duarte-mendonca/oficina-billing-service) | orçamento, decisão do cliente, Pix, estorno | PostgreSQL | dinheiro exige ACID e unicidade garantida pelo banco |
| [Execution](https://github.com/victor-duarte-mendonca/oficina-execution-service) | fila de diagnóstico e reparo | DynamoDB | acesso por chave e por fila, sem junções; NoSQL |

Nenhum serviço lê o banco de outro: os dados necessários viajam nas mensagens ([`contracts/`](../contracts)).

## 2. Saga — caminho feliz

```mermaid
sequenceDiagram
  participant A as Atendimento
  participant O as OS (orquestrador)
  participant B as Billing
  participant S as Stripe
  participant E as Execution
  A->>O: send-for-approval
  O->>B: GenerateBudget
  B-->>O: BudgetGenerated
  A->>B: aprova o orçamento
  B-->>O: BudgetApproved
  O->>B: RequestPayment
  B->>S: PaymentIntent (Pix)
  B-->>O: PaymentRequested
  S->>B: webhook (consultado antes de aceitar)
  B-->>O: PaymentApproved
  O->>E: EnqueueExecution
  E-->>O: ExecutionEnqueued, ExecutionStarted, ExecutionFinished
  Note over O: OS FINISHED, Saga COMPLETED
```

## 3. Compensação — falha na execução depois do pagamento

```mermaid
sequenceDiagram
  participant O as OS (orquestrador)
  participant E as Execution
  participant B as Billing
  participant S as Stripe
  E-->>O: ExecutionFailed
  O->>B: RefundPayment
  B->>S: estorno
  alt estorno concluído
    B-->>O: PaymentRefunded
    O->>B: VoidBudget
    B-->>O: BudgetVoided
    Note over O: estoque devolvido, OS CANCELLED
  else estorno recusado
    B-->>O: PaymentRefundFailed
    Note over O: COMPENSATION_PENDING, alerta e retry manual
  end
```

## 4. Estados da ordem de serviço

```mermaid
stateDiagram-v2
  [*] --> RECEIVED
  RECEIVED --> IN_DIAGNOSIS
  IN_DIAGNOSIS --> AWAITING_APPROVAL
  AWAITING_APPROVAL --> AWAITING_PAYMENT
  AWAITING_PAYMENT --> AWAITING_EXECUTION
  AWAITING_EXECUTION --> IN_EXECUTION
  IN_EXECUTION --> FINISHED
  FINISHED --> DELIVERED
  AWAITING_APPROVAL --> CANCELLED: recusa ou expiração
  AWAITING_PAYMENT --> CANCELLED: Pix esgotado
  AWAITING_EXECUTION --> CANCELLED: estorno
  IN_EXECUTION --> CANCELLED: estorno
```

O cancelamento manual (ADMIN) vale para qualquer estado não terminal e compensa os passos já concluídos.

## 5. Observabilidade

O consumidor continua o `traceparent` do envelope, e os spans levam `saga.id` e `workorder.id`. A aprovação do cliente
e o webhook da Stripe são requisições novas, portanto abrem outro trace; a OS inteira é seguida por esses atributos.
Alertas e dashboard da Saga: `observability/` em `oficina-infra-k8s`; alarmes das DLQs no CloudWatch.
