# Tech Challenge — Fase 4 (texto-base do PDF do portal)

> Preencher os campos entre colchetes e exportar para PDF. O diagrama está em
> [`arquitetura-fase4.md`](arquitetura-fase4.md) (copiar como imagem).

## Participante

[nome completo] — RM [número] — [usuário no Discord]

## Links

- OS Service: https://github.com/victor-duarte-mendonca/oficina-app
- Billing Service: https://github.com/victor-duarte-mendonca/oficina-billing-service
- Execution Service: https://github.com/victor-duarte-mendonca/oficina-execution-service
- Autenticação e API Gateway: https://github.com/victor-duarte-mendonca/oficina-auth-lambda
- Infraestrutura Kubernetes: https://github.com/victor-duarte-mendonca/oficina-infra-k8s
- Infraestrutura de banco: https://github.com/victor-duarte-mendonca/oficina-infra-database
- Vídeo: [link]

## Diagrama da arquitetura

[inserir a imagem da seção 1 de arquitetura-fase4.md]

## Divisão em serviços

| Serviço | Responsabilidade | Banco | Justificativa |
|---|---|---|---|
| OS | cadastros, ordem de serviço, estoque, histórico, Saga | PostgreSQL | dados relacionais; estado da Saga na mesma transação da OS |
| Billing | orçamento, aprovação, Pix, estorno | PostgreSQL | dinheiro exige ACID e unicidade garantida pelo banco |
| Execution | fila de diagnóstico e reparo | DynamoDB | acesso por chave e fila, sem junções |

Cada serviço tem repositório, pipeline e banco próprios; nenhum acessa o banco de outro.

## Estratégia da Saga: orquestrada

O orquestrador fica no OS Service, dono da ordem de serviço: cada passo é uma transição desse agregado, e o estado da
Saga muda na mesma transação. A coreografia espalharia as etapas e compensações por três serviços, dificultando
depurar, testar e demonstrar. Custo aceito: o OS é um ponto central e conhece os comandos dos participantes, mitigado
por estado persistido, timeouts, outbox, consumo idempotente e DLQ.

Compensações: orçamento anulado, estorno do pagamento, estoque devolvido e OS cancelada. Se o estorno falha, a Saga
para em `COMPENSATION_PENDING`, gera alerta e aceita nova tentativa manual.

## Tecnologias

| Tecnologia | Motivo |
|---|---|
| Java 21 e Quarkus, arquitetura hexagonal | continuidade das fases anteriores e baixo consumo de memória no nó único |
| SQS FIFO com DLQ | gerenciado, ordem por ordem de serviço, sem operar um broker no cluster |
| Stripe (Pix, modo de teste) | atrás de uma porta, o que permitiu trocar o provedor sem tocar no domínio |
| k3s em EC2 e Terraform | custo compatível com o AWS Academy |
| GitHub Actions e SonarCloud | pipeline independente por serviço com gate de qualidade |
| OpenTelemetry e New Relic | traces, métricas, logs e alertas num só lugar |

## Qualidade

| Serviço | Cobertura de linhas | Cobertura de ramos |
|---|---|---|
| OS | 94,1% | 79,7% |
| Billing | 94,8% | 85,3% |
| Execution | 96,8% | 84,0% |

BDD em Cucumber cobre o fluxo completo e as compensações; o build reprova abaixo de 80% de linhas.

## Limitações conhecidas

- Nó único de Kubernetes: sem alta disponibilidade.
- Aprovação do cliente e webhook de pagamento abrem um trace novo; a correlação é por identificador da Saga.
- Credenciais AWS dos pods pelo perfil da instância, restritas por NetworkPolicy (limite do AWS Academy).
