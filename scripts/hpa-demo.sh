#!/usr/bin/env bash
# Demonstração de escala do HPA (RUNBOOK §5). Gera carga de dentro do cluster, porque o curl do Windows
# não sustenta requisições suficientes para cruzar 70% de CPU.
#
# Uso:   scripts/hpa-demo.sh start | watch | stop
#   start  cria 3 pods busybox em kube-system (a NetworkPolicy da app só aceita entrada de kube-system e newrelic)
#   watch  repete a cada 20 s: HPA, pods da app e uso do node (Ctrl+C para sair)
#   stop   apaga os pods de carga (inicia o scale-in, ~3 min de estabilização)
set -euo pipefail

export MSYS_NO_PATHCONV=1 AWS_DEFAULT_REGION="${AWS_DEFAULT_REGION:-us-east-1}" PYTHONUTF8=1
cd "$(dirname "$0")/.."

URL="http://oficina-service.oficina.svc.cluster.local/q/health/ready"

case "${1:-}" in
  start)
    ./scripts/k3s-exec.sh prod "for i in 1 2 3; do kubectl -n kube-system run load-\$i --image=busybox:1.36 --restart=Never -- sh -c 'while true; do wget -q -O /dev/null $URL; done'; done"
    ;;
  more)
    ./scripts/k3s-exec.sh prod "for i in 4 5; do kubectl -n kube-system run load-\$i --image=busybox:1.36 --restart=Never -- sh -c 'while true; do wget -q -O /dev/null $URL; done'; done"
    ;;
  watch)
    while true; do
      ./scripts/k3s-exec.sh prod "date +%T; kubectl -n oficina get hpa --no-headers; kubectl -n oficina get pods --no-headers | awk '{print \$1,\$3}'; kubectl top nodes --no-headers"
      echo ----
      sleep 20
    done
    ;;
  stop)
    ./scripts/k3s-exec.sh prod "kubectl -n kube-system delete pod load-1 load-2 load-3 load-4 load-5 --ignore-not-found"
    ;;
  *)
    echo "uso: $0 start | more | watch | stop" >&2
    exit 1
    ;;
esac
