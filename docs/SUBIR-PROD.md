# Subir a produção (Fase 4)

Cada passo espera o anterior terminar. Os workflows de produção pedem a sua aprovação.

## Uma vez só (secrets, já gravados em 2026-12-07)

Licença do New Relic (o comando pede o valor sem exibir), em `oficina-billing-service` e `oficina-execution-service`:

```powershell
gh secret set NEW_RELIC_LICENSE_KEY --env producao --repo victor-duarte-mendonca/oficina-billing-service
```

```powershell
gh secret set NEW_RELIC_LICENSE_KEY --env producao --repo victor-duarte-mendonca/oficina-execution-service
```

Chave do gateway igual nos quatro repositórios e chave JWT no auth-lambda:

```powershell
powershell -ExecutionPolicy Bypass -File C:\Users\victo\Desktop\Projetos\FIAP\oficina-app\scripts\gateway-secrets-hml.ps1 -Ambiente producao
```

Saga ligada em produção:

```powershell
gh variable set APP_SAGA_ENABLED --env producao --body true --repo victor-duarte-mendonca/oficina-app
```

## A cada sessão do Lab

1. Atualizar as credenciais (`scripts\aws-secrets.ps1`) e o `ALLOWED_CIDR` se o IP mudou.
2. `oficina-infra-k8s`: *Run workflow* (Terraform) em `main`, workspace `prod`.
3. `oficina-infra-database`: idem.
4. Deploy do `oficina-app`.
5. Deploy do Billing e do Execution:

```powershell
gh workflow run deploy.yml --ref main --repo victor-duarte-mendonca/oficina-billing-service
```

```powershell
gh workflow run deploy.yml --ref main --repo victor-duarte-mendonca/oficina-execution-service
```

6. `oficina-auth-lambda`: deploy (API Gateway).
7. Rodar de novo o deploy do Billing, para apontar o webhook da Stripe ao gateway.
8. `oficina-infra-k8s`: workflow de observabilidade em `main`, workspace `prod`.
9. Validar com a coleção `Oficina-Fase4-Fluxo-OS` e conferir o New Relic.

## Ao terminar

`destroy`: auth-lambda, depois infra-database, depois infra-k8s; conferir órfãos.
