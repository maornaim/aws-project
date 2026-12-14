load_balancer_belongs_to_project() {
  local tags="${1//$'\r'/}"
  local cluster_tag="kubernetes.io/cluster/$CLUSTER_NAME"
  local service_tag="default/$SERVICE_NAME"

  grep -Fxq "$cluster_tag"$'\towned' <<<"$tags" &&
    grep -Fxq 'kubernetes.io/service-name'$'\t'"$service_tag" <<<"$tags"
}

delete_classic_load_balancers() {
  local load_balancer_names
  local load_balancer_name
  local remaining_name
  local tags
  local -a deleted_load_balancers=()

  load_balancer_names=$(aws elb describe-load-balancers \
    --region "$AWS_REGION" \
    --query 'LoadBalancerDescriptions[].LoadBalancerName' \
    --output text)

  for load_balancer_name in $load_balancer_names; do
    tags=$(aws elb describe-tags \
      --region "$AWS_REGION" \
      --load-balancer-names "$load_balancer_name" \
      --query 'TagDescriptions[0].Tags[].[Key,Value]' \
      --output text)

    if load_balancer_belongs_to_project "$tags"; then
      echo "Deleting project Classic Load Balancer: $load_balancer_name"
      aws elb delete-load-balancer \
        --region "$AWS_REGION" \
        --load-balancer-name "$load_balancer_name"
      deleted_load_balancers+=("$load_balancer_name")
    fi
  done

  for load_balancer_name in "${deleted_load_balancers[@]}"; do
    for _ in {1..60}; do
      remaining_name=$(aws elb describe-load-balancers \
        --region "$AWS_REGION" \
        --query "LoadBalancerDescriptions[?LoadBalancerName=='$load_balancer_name'].LoadBalancerName" \
        --output text) || return 1
      if [[ -z "$remaining_name" ]]; then
        echo "Classic Load Balancer deleted: $load_balancer_name"
        break
      fi
      sleep 5
    done

    if [[ -n "$remaining_name" ]]; then
      echo "Classic Load Balancer still exists after timeout: $load_balancer_name" >&2
      return 1
    fi
  done
}

delete_v2_load_balancers() {
  local load_balancer_arns
  local load_balancer_arn
  local tags
  local -a deleted_load_balancers=()

  load_balancer_arns=$(aws elbv2 describe-load-balancers \
    --region "$AWS_REGION" \
    --query 'LoadBalancers[].LoadBalancerArn' \
    --output text)

  for load_balancer_arn in $load_balancer_arns; do
    tags=$(aws elbv2 describe-tags \
      --region "$AWS_REGION" \
      --resource-arns "$load_balancer_arn" \
      --query 'TagDescriptions[0].Tags[].[Key,Value]' \
      --output text)

    if load_balancer_belongs_to_project "$tags"; then
      echo "Deleting project ELBv2 Load Balancer: $load_balancer_arn"
      aws elbv2 delete-load-balancer \
        --region "$AWS_REGION" \
        --load-balancer-arn "$load_balancer_arn"
      deleted_load_balancers+=("$load_balancer_arn")
    fi
  done

  for load_balancer_arn in "${deleted_load_balancers[@]}"; do
    aws elbv2 wait load-balancers-deleted \
      --region "$AWS_REGION" \
      --load-balancer-arns "$load_balancer_arn" || return 1
    echo "ELBv2 Load Balancer deleted: $load_balancer_arn"
  done
}

stop_environment() {
  local cluster_exists
  local cluster_context
  local argo_application_type
  cluster_exists=$(aws eks list-clusters --region "$AWS_REGION" \
    --query "contains(clusters, '$CLUSTER_NAME')" --output json)

  if [[ "$cluster_exists" == "true" ]]; then
    cluster_context=$(aws eks describe-cluster --region "$AWS_REGION" \
      --name "$CLUSTER_NAME" --query 'cluster.arn' --output text)
    aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME"
    argo_application_type=$(kubectl --context "$cluster_context" get crd \
      applications.argoproj.io --ignore-not-found -o name)
    if [[ -n "$argo_application_type" ]]; then
      kubectl --context "$cluster_context" delete application "$APP_NAME" \
        -n "$ARGO_NAMESPACE" --ignore-not-found --timeout=300s
    fi
    kubectl --context "$cluster_context" delete service "$SERVICE_NAME" \
      -n default --ignore-not-found --wait=false
  fi

  delete_classic_load_balancers
  delete_v2_load_balancers

  if [[ "$cluster_exists" == "true" ]]; then
    kubectl --context "$cluster_context" delete service "$SERVICE_NAME" \
      -n default --ignore-not-found --timeout=300s
  fi

  terraform -chdir="$CLOUDFRONT_TERRAFORM_DIR" init
  terraform -chdir="$CLOUDFRONT_TERRAFORM_DIR" destroy \
    -var="cloudfront_origin_domain=example.com"

  terraform -chdir="$TERRAFORM_DIR" destroy \
    -target=aws_vpc.tel_aviv
}
