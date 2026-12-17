#!/bin/bash -e
REPOSITORY_CONFIG=${PWD}/helm-repositories.yaml

# Succeeds if charts/ holds exactly the <name>-<version>.tgz archives pinned in Chart.lock.
deps_match_lock() {
    local chart_dir="$1"
    if [ ! -f "${chart_dir}/Chart.lock" ]; then
        # no lock: fine only if the chart declares no dependencies
        ! grep -q '^dependencies:' "${chart_dir}/Chart.yaml"
        return
    fi
    local expected actual
    expected=$(awk '/^dependencies:/{d=1; next} /^[^ -]/{d=0}
                    d && $1=="-" && $2=="name:" {n=$3}
                    d && $1=="version:" {print n "-" $2 ".tgz"}' "${chart_dir}/Chart.lock" | sort -u)
    actual=$(cd "${chart_dir}/charts" 2>/dev/null && ls -1 -- *.tgz 2>/dev/null | sort)
    [ "${expected}" = "${actual}" ]
}

# Succeeds if every http(s) dependency repository in Chart.yaml is in ${REPOSITORY_CONFIG}.
# Checked even when charts/ is up to date, since CI always runs "helm dependency build",
# which fails for repositories missing from ${REPOSITORY_CONFIG}.
repos_configured() {
    local chart_dir="$1" url ok=0
    for url in $(sed -n 's/^[[:space:]-]*repository:[[:space:]]*//p' "${chart_dir}/Chart.yaml" | tr -d "\"'"); do
        case "${url}" in http://*|https://*) ;; *) continue ;; esac
        if ! sed -n 's/^[[:space:]]*url:[[:space:]]*//p' "${REPOSITORY_CONFIG}" | sed 's|/$||' | grep -qxF "${url%/}"; then
            echo "repository ${url} is missing from $(basename "${REPOSITORY_CONFIG}"), add it with:"
            echo "  helm repo add <name> ${url} --repository-config $(basename "${REPOSITORY_CONFIG}")"
            ok=1
        fi
    done
    return ${ok}
}

for chart in $(find . -name Chart.yaml); do
    echo "${chart}"
    chart_dir="$(dirname $chart)"
    repos_configured "${chart_dir}"
    if ! deps_match_lock "${chart_dir}"; then
        echo "building helm dependencies"
        helm dependency build "${chart_dir}" --repository-config "${REPOSITORY_CONFIG}"
    fi
    extra_args=()
    case "${chart_dir}" in
        # Same as skipSchemaValidation in infrastructure/infrastructure/templates/authelia.yaml:
        # Helm >= 4.3.3 no longer resolves the chart's remote schema $refs.
        # https://github.com/helm/helm/issues/33046
        ./infrastructure/authelia) extra_args+=(--skip-schema-validation) ;;
    esac
    helm template "$(basename "${chart_dir}")" "${chart_dir}" --values "${chart_dir}/values.yaml" --api-versions monitoring.coreos.com/v1 "${extra_args[@]}" > /dev/null
done
