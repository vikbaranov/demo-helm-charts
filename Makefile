HELM_VERSION := 4.3.3
KUBECONFORM_VERSION := 0.8.0
HELM_UNITTEST_VERSION := 1.3.0
K8S_SCHEMAS_SHA := 8f3a9bddccbbf525cf0ec3580f752659011e1fa8
K8S_SCHEMAS := https://raw.githubusercontent.com/yannh/kubernetes-json-schema/$(K8S_SCHEMAS_SHA)/{{.NormalizedKubernetesVersion}}-standalone{{.StrictSuffix}}/{{.ResourceKind}}{{.KindSuffix}}.json
CRD_SCHEMAS_SHA := d2e317b7e8745be8edec578f8fab731be1a4a345
CRD_SCHEMAS := https://raw.githubusercontent.com/datreeio/CRDs-catalog/$(CRD_SCHEMAS_SHA)/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json
KUBERNETES_VERSION := 1.34.0
CHARTS := $(wildcard charts/*)

OS := $(shell uname -s | tr A-Z a-z)
ARCH := $(shell uname -m | sed 's/x86_64/amd64/;s/aarch64/arm64/')
BIN := $(CURDIR)/.bin
export PATH := $(BIN):$(PATH)

.PHONY: lint validate test tools

tools:
	@helm version --short 2>/dev/null | grep -q '^v$(HELM_VERSION)+' || { \
		mkdir -p $(BIN) && curl -fsSL https://get.helm.sh/helm-v$(HELM_VERSION)-$(OS)-$(ARCH).tar.gz | \
		tar -xz -C $(BIN) --strip-components=1 $(OS)-$(ARCH)/helm; }
	@kubeconform -v 2>/dev/null | grep -qx 'v$(KUBECONFORM_VERSION)' || { \
		mkdir -p $(BIN) && curl -fsSL https://github.com/yannh/kubeconform/releases/download/v$(KUBECONFORM_VERSION)/kubeconform-$(OS)-$(ARCH).tar.gz | \
		tar -xz -C $(BIN) kubeconform; }

lint: tools
	@for c in $(CHARTS); do helm lint --strict $$c -f $$c/ci/example-values.yaml || exit 1; done

validate: tools
	@for c in $(CHARTS); do \
		helm template release $$c -n demo -f $$c/ci/example-values.yaml | \
		kubeconform -strict -summary -kubernetes-version $(KUBERNETES_VERSION) \
			-schema-location '$(K8S_SCHEMAS)' -schema-location '$(CRD_SCHEMAS)' || exit 1; \
	done

test: tools
	@helm plugin list | grep -q '^unittest[[:space:]]*$(HELM_UNITTEST_VERSION)' || \
		helm plugin install https://github.com/helm-unittest/helm-unittest --version v$(HELM_UNITTEST_VERSION) --verify=false
	@for c in $(CHARTS); do helm unittest $$c || exit 1; done
