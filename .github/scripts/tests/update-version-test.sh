#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"

kroxy=components/kroxylicious/base/kustomization.yaml
strimzi=components/core/base/strimzi-operator/kustomization.yaml
prom=components/metrics/base/prometheus-operator/kustomization.yaml
mkdir -p "$(dirname "$kroxy")" "$(dirname "$strimzi")" "$(dirname "$prom")" bin
cp "$root/update-version.sh" .
printf '%s\n' 'resources:' '  - https://github.com/kroxylicious/kroxylicious/releases/download/v0.25.0/kroxylicious-operator-0.25.0-install.yaml' > "$kroxy"
printf '%s\n' 'resources:' '  - https://github.com/strimzi/strimzi-kafka-operator/releases/download/1.3.1/strimzi-cluster-operator-1.3.1.yaml' > "$strimzi"
printf '%s\n' 'resources:' '  - https://github.com/prometheus-operator/prometheus-operator/releases/download/v0.95.2/bundle.yaml' > "$prom"
cp "$kroxy" original.yaml

cat > bin/curl <<'EOF'
#!/usr/bin/env bash
case "${*: -1}" in
    'https://api.github.com/repos/kroxylicious/kroxylicious/releases?per_page=20')
        printf '%s\n' '    "tag_name": "v0.26.0",' '    "tag_name": "v0.25.0",'
        ;;
    'https://api.github.com/repos/prometheus-operator/prometheus-operator/releases?per_page=20')
        printf '%s\n' '    "tag_name": "v0.96.0",' '    "tag_name": "v0.95.2",'
        ;;
    'https://github.com/kroxylicious/kroxylicious/releases/tag/v0.26.0'|\
    'https://github.com/strimzi/strimzi-kafka-operator/releases/tag/1.3.2'|\
    'https://github.com/prometheus-operator/prometheus-operator/releases/tag/v0.96.0')
        printf '200'
        ;;
    *) printf '404' ;;
esac
EOF
chmod +x bin/curl
export PATH="$tmp/bin:$PATH"

output=$(bash update-version.sh --dry-run kroxylicious 0.26.0)
grep -F 'v0.26.0/kroxylicious-operator-0.26.0-install.yaml' <<< "$output"
cmp original.yaml "$kroxy"

output=$(bash update-version.sh --help)
grep -F 'kroxylicious' <<< "$output"
output=$(bash update-version.sh --list kroxylicious)
grep -F 'v0.25.0  (current)' <<< "$output"
bash update-version.sh --check kroxylicious 0.26.0
bash update-version.sh --check strimzi 1.3.2
output=$(bash update-version.sh --list prometheus-operator)
grep -F 'v0.95.2  (current)' <<< "$output"
bash update-version.sh --check prometheus-operator 0.96.0
cmp original.yaml "$kroxy"

output=$(bash update-version.sh kroxylicious 0.26.0)
grep -F 'kubectl kustomize overlays/kroxylicious/base/ && kubectl kustomize overlays/kroxylicious/stack/' <<< "$output"
sed 's/0\.25\.0/0.26.0/g' original.yaml > expected.yaml
diff -u expected.yaml "$kroxy"
output=$(bash update-version.sh kroxylicious 0.26.0)
grep -F 'Already at version 0.26.0' <<< "$output"
cmp expected.yaml "$kroxy"
