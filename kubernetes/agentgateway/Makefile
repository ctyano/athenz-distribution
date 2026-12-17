SHELL = /bin/sh

.PHONY: deploy test

deploy:
	sh deploy.sh

test:
	@script=$$(cat test.sh) && test -n "$$script" || exit 1; \
	kubectl -n athenz get secret agentgateway-keycloak-user \
		-o go-template='{{.data.password | base64decode}}{{"\n"}}' | \
		kubectl -n athenz exec -i deployment/athenz-cli -- sh -c "$$script"
