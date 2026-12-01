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

for chart in $(find . -name Chart.yaml); do
    echo "${chart}"
    chart_dir="$(dirname $chart)"
    if ! deps_match_lock "${chart_dir}"; then
        echo "building helm dependencies"
        helm dependency build "${chart_dir}" --repository-config "${REPOSITORY_CONFIG}"
    fi
    helm template "$(basename "${chart_dir}")" "${chart_dir}" --values "${chart_dir}/values.yaml" --api-versions monitoring.coreos.com/v1 > /dev/null
done
