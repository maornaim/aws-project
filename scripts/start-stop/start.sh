start_environment() {
  terraform -chdir="$TERRAFORM_DIR" apply

  local load_balancer_security_group_id
  load_balancer_security_group_id=$(terraform -chdir="$TERRAFORM_DIR" output -raw cloudfront_load_balancer_security_group_id) || return 1

  if [[ ! "$load_balancer_security_group_id" =~ ^sg-[0-9a-f]+$ ]]; then
    echo "Invalid load balancer security group ID: $load_balancer_security_group_id" >&2
    return 1
  fi

  aws eks update-kubeconfig \
    --name "$CLUSTER_NAME" \
    --region "$AWS_REGION"

  SECRET_ARN=$(aws rds describe-db-instances \
    --db-instance-identifier "$DB_INSTANCE_NAME" \
    --region "$AWS_REGION" \
    --query "DBInstances[0].MasterUserSecret.SecretArn" \
    --output text)

  DB_PASSWORD=$(aws secretsmanager get-secret-value \
    --secret-id "$SECRET_ARN" \
    --region "$AWS_REGION" \
    --query SecretString \
    --output text |
    python -c 'import json,sys; print(json.load(sys.stdin)["password"])')

  DB_HOST=$(terraform -chdir="$TERRAFORM_DIR" output -raw rds_host)

  kubectl create configmap "$DB_CONFIG_MAP" \
    --from-literal=DB_HOST="$DB_HOST" \
    --dry-run=client -o yaml | kubectl apply -f -

  kubectl delete secret "$DB_SECRET" --ignore-not-found

  kubectl create secret generic "$DB_SECRET" \
    --from-literal=POSTGRES_USER=postgres \
    --from-literal=POSTGRES_PASSWORD="$DB_PASSWORD" \
    --from-literal=POSTGRES_DB=dashboard

  APP_SECRET_KEY_VALUE=$(python -c 'import secrets; print(secrets.token_hex(32))')

  kubectl delete secret "$APP_SESSION_SECRET" --ignore-not-found

  kubectl create secret generic "$APP_SESSION_SECRET" \
    --from-literal=SECRET_KEY="$APP_SECRET_KEY_VALUE"

  unset APP_SECRET_KEY_VALUE

  kubectl delete job db-init --ignore-not-found
  kubectl apply -f "$DB_JOB_FILE"
  kubectl wait --for=condition=complete job/db-init --timeout=180s

  helm upgrade --install monitoring \
    oci://ghcr.io/prometheus-community/charts/kube-prometheus-stack \
    --namespace monitoring \
    --create-namespace \
    --version "$MONITORING_VERSION" \
    --values "$MONITORING_VALUES_FILE" \
    --wait \
    --timeout 5m

  helm repo add metrics-server \
    https://kubernetes-sigs.github.io/metrics-server/ \
    --force-update

  helm upgrade --install metrics-server \
    metrics-server/metrics-server \
    --namespace kube-system \
    --version "$METRICS_SERVER_VERSION" \
    --wait \
    --timeout 5m

  helm upgrade --install argocd \
    oci://ghcr.io/argoproj/argo-helm/argo-cd \
    --namespace "$ARGO_NAMESPACE" \
    --create-namespace \
    --version "$ARGOCD_VERSION" \
    --wait \
    --timeout 5m

  sed "s/__LOAD_BALANCER_SECURITY_GROUP_ID__/$load_balancer_security_group_id/" "$ARGO_APPLICATION_FILE" |
    kubectl apply -f -
  kubectl wait --for=jsonpath='{.status.sync.status}'=Synced application/"$APP_NAME" -n "$ARGO_NAMESPACE" --timeout=300s
  kubectl wait --for=jsonpath='{.status.health.status}'=Healthy application/"$APP_NAME" -n "$ARGO_NAMESPACE" --timeout=300s

  kubectl get service "$SERVICE_NAME"

  kubectl wait \
    --for=jsonpath='{.status.loadBalancer.ingress}' \
    service/"$SERVICE_NAME" \
    --timeout=5m

  LOAD_BALANCER_HOSTNAME=$(kubectl get service "$SERVICE_NAME" \
    -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')

  terraform -chdir="$CLOUDFRONT_TERRAFORM_DIR" init

  terraform -chdir="$CLOUDFRONT_TERRAFORM_DIR" apply \
    -var="cloudfront_origin_domain=$LOAD_BALANCER_HOSTNAME"

  echo "Application URL:"
  terraform -chdir="$CLOUDFRONT_TERRAFORM_DIR" output -raw cloudfront_url
  echo
}
