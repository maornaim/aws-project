test_cookie_file=""

cleanup() {
  if [[ -n "$test_cookie_file" && -f "$test_cookie_file" ]]; then
    rm -f "$test_cookie_file"
  fi

  docker compose -f compose.test.yml down -v
}

integration_test() {
  trap cleanup EXIT

  docker compose -f compose.test.yml up -d --build --wait

  curl --fail http://localhost:5000/health
  curl --fail --silent http://localhost:8000/metrics | grep flask_http_request_total
  curl --fail http://localhost:5000/
  curl --fail http://localhost:5000/ready
  curl --fail http://localhost:5000/test-db

  curl --fail \
    -X POST \
    -H "Content-Type: application/json" \
    -d '{"username":"ci-test","email":"ci-test@example.com","password":"test-password"}' \
    http://localhost:5000/users

  curl --fail \
    -X POST \
    -d "username=form-test" \
    -d "email=form-test@example.com" \
    -d "password=test-password" \
    -d "confirm_password=test-password" \
    http://localhost:5000/register

  test_cookie_file="$(mktemp)"

  curl --fail \
    -c "$test_cookie_file" \
    -X POST \
    -d "username=form-test" \
    -d "password=test-password" \
    http://localhost:5000/login

  curl --fail --silent \
    -b "$test_cookie_file" \
    -H "Content-Type: application/json" \
    -d '{"score":250}' \
    http://localhost:5000/score | grep '"high_score":250'

  curl --fail --silent \
    -b "$test_cookie_file" \
    -H "Content-Type: application/json" \
    -d '{"score":100}' \
    http://localhost:5000/score | grep '"high_score":250'

  curl --fail --silent \
    -b "$test_cookie_file" \
    http://localhost:5000/leaderboard | grep 'form-test'

  curl --fail http://localhost:5000/users
}
