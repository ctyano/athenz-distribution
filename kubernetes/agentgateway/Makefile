SHELL = /bin/sh

.PHONY: deploy test

deploy:
	sh deploy.sh

test:
	@{ kubectl -n athenz get secret agentgateway-keycloak-user -o jsonpath='{.data.password}' | base64 -d; \
		printf '\n'; cat test.sh; } | \
		kubectl -n athenz exec -i deployment/athenz-cli -- sh -s
