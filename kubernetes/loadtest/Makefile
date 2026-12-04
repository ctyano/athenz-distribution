ifeq ($(DOCKERIO_REGISTRY),)
DOCKERIO_REGISTRY=docker.io
endif
ifeq ($(GHCR_REGISTRY),)
GHCR_REGISTRY=ghcr.io
endif
ifeq ($(QUAYIO_REGISTRY),)
QUAYIO_REGISTRY=quay.io
endif
ifeq ($(DOCKER_REGISTRY),)
DOCKER_REGISTRY=$(GHCR_REGISTRY)/ctyano/
endif
ifeq ($(DOCKER_REGISTRY_EXTERNAL),)
DOCKER_REGISTRY_EXTERNAL=$(GHCR_REGISTRY)/ctyano/
endif
ifeq ($(PUSH),)
PUSH := false
endif
ifeq ($(PUSH),true)
REPORT_OPTION := -reporter=plot
else
REPORT_OPTION :=
endif

BUNDLE_LOADTEST_CASE := client2grpcauthorizer
BUNDLE_LOADTEST_DEPLOYMENT := deployment/authorizer-deployment

.PHONY: run-athenz-grpc-authorizer-loadtest report-athenz-grpc-authorizer-loadtest

debug:
	@echo $(PUSH)

clean-athenz-loadtest:
	kubectl delete -k kustomize

kustomize-edit-athenz-loadtest-image:
	if [ "$(DOCKER_REGISTRY_EXTERNAL)" != "ghcr.io/ctyano/" ]; then \
	( \
	cd kustomize \
	&& kustomize edit set image ghcr.io/ctyano/docker-vegeta:latest=$(DOCKER_REGISTRY_EXTERNAL)docker-vegeta:latest \
	) \
	fi

deploy-athenz-loadtest: kustomize-edit-athenz-loadtest-image
	kubectl apply -k kustomize

test-athenz-loadtest:
	WAITING_TIMEOUT=60s; \
	kubectl -n athenz rollout status deployment/vegeta --timeout=$${WAITING_TIMEOUT} \
	|| ( \
		printf "\n\n** vegeta deployment did not complete rollout within $${WAITING_TIMEOUT} **\n\n"; \
		kubectl -n athenz get all; \
		kubectl -n athenz logs deployment/vegeta --all-containers=true --tail=200 ||:; \
		kubectl -n athenz describe deployment vegeta ||:; \
		exit 1; \
	)
	kubectl -n athenz get all
	@echo ""
	@echo "**************************************"
	@echo "* Loadtest was deployed successfully *"
	@echo "**************************************"
	@echo ""

run-athenz-envoy-loadtest:
	CASE=client2echoserver; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://client.athenz.svc.cluster.local/$$CASE\" | vegeta attack -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	CASE=client2extauthz; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://client.athenz.svc.cluster.local/$$CASE\" | vegeta attack -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	CASE=client2extauthzmtls; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://client.athenz.svc.cluster.local/$$CASE\" | vegeta attack -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	CASE=client2filterauthzmtls; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://client.athenz.svc.cluster.local/$$CASE\" | vegeta attack -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	CASE=client2filterauthzjwt; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://client.athenz.svc.cluster.local/$$CASE\" | vegeta attack -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	CASE=client2filterauthzmtlsjwt; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://client.athenz.svc.cluster.local/$$CASE\" | vegeta attack -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	CASE=client2webhookauthzmtls; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://client.athenz.svc.cluster.local/$$CASE\" | vegeta attack -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	CASE=client2webhookauthzjwt; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://client.athenz.svc.cluster.local/$$CASE\" | vegeta attack -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	CASE=client2webhookauthzmtlsjwt; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://client.athenz.svc.cluster.local/$$CASE\" | vegeta attack -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	CASE=client2authzproxy; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://client.athenz.svc.cluster.local/$$CASE\" | vegeta attack -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	@bundle_deployment=$$(kubectl -n provider get $(BUNDLE_LOADTEST_DEPLOYMENT) --ignore-not-found -o name) || exit 1; \
	if [ -n "$$bundle_deployment" ]; then $(MAKE) run-athenz-grpc-authorizer-loadtest; fi
	@echo ""
	@echo "**************************************"
	@echo "**  Loadtest completed successfully **"
	@echo "**************************************"
	@echo ""

report-athenz-envoy-loadtest:
	CASE=client2echoserver; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	CASE=client2extauthz; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	CASE=client2extauthzmtls; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	CASE=client2filterauthzmtls; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	CASE=client2filterauthzjwt; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	CASE=client2filterauthzmtlsjwt; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	CASE=client2webhookauthzmtls; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	CASE=client2webhookauthzjwt; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	CASE=client2webhookauthzmtlsjwt; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	CASE=client2authzproxy; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	@bundle_deployment=$$(kubectl -n provider get $(BUNDLE_LOADTEST_DEPLOYMENT) --ignore-not-found -o name) || exit 1; \
	if [ -n "$$bundle_deployment" ]; then $(MAKE) report-athenz-grpc-authorizer-loadtest; fi
	@echo ""
	@echo "**************************************"
	@echo "* Loadtest result is printed to html *"
	@echo "**************************************"
	@echo ""

run-athenz-grpc-authorizer-loadtest:
	kubectl -n provider rollout status $(BUNDLE_LOADTEST_DEPLOYMENT) --timeout=240s
	kubectl -n athenz exec deployment/vegeta -- /bin/sh -ec '\
	  printf "%s\n" "GET https://client.athenz.svc.cluster.local/$(BUNDLE_LOADTEST_CASE)" | \
	    vegeta attack -workers=100 -rate=100 -duration=30s -keepalive=false -output=/data/$(BUNDLE_LOADTEST_CASE).bin; \
	  vegeta report -inputs=/data/$(BUNDLE_LOADTEST_CASE).bin'

report-athenz-grpc-authorizer-loadtest:
	kubectl -n athenz exec deployment/vegeta -- \
	  vegeta report -reporter=plot -inputs=/data/$(BUNDLE_LOADTEST_CASE).bin > ../../$(BUNDLE_LOADTEST_CASE).html

run-athenz-sidecar-loadtest:
	CASE=tokensidecar; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://client.athenz.svc.cluster.local/$$CASE\" | vegeta attack -header \"X-Athenz-Domain: athenz\" -header \"X-Athenz-Role: envoyclients\" -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	accesstoken=$$(kubectl -n athenz exec -it deployment/athenz-cli -c athenz-cli -- /bin/sh -c "curl -s -H\"X-Athenz-Domain: athenz\" -H\"X-Athenz-Role: envoyclients\" https://client.athenz.svc.cluster.local/tokensidecar | jq -r .accesstoken" | xargs echo -n); \
	CASE=authorizationsidecar; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://authorizer.athenz.svc.cluster.local/$$CASE\" | vegeta attack -header \"Authorization: Bearer $${accesstoken}\" -header \"X-Athenz-Action: get\" -header \"X-Athenz-Resource: /extauthz\" -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	@echo ""
	@echo "**************************************"
	@echo "**  Loadtest completed successfully **"
	@echo "**************************************"
	@echo ""

report-athenz-sidecar-loadtest:
	CASE=tokensidecar; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	CASE=authorizationsidecar; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	@echo ""
	@echo "**************************************"
	@echo "* Loadtest result is printed to html *"
	@echo "**************************************"
	@echo ""

run-athenz-envoyfilter-loadtest:
	accesstoken=$$(kubectl -n athenz exec -it deployment/athenz-cli -c athenz-cli -- /bin/sh -c "curl -s -H\"X-Athenz-Domain: athenz\" -H\"X-Athenz-Role: envoyclients\" https://client.athenz.svc.cluster.local/tokensidecar | jq -r .accesstoken" | xargs echo -n); \
	CASE=envoyjwtfilter; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://authzenvoy.athenz.svc.cluster.local/jwtauthn\" | vegeta attack -header \"Authorization: Bearer $${accesstoken}\" -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	@echo ""
	@echo "**************************************"
	@echo "**  Loadtest completed successfully **"
	@echo "**************************************"
	@echo ""

report-athenz-envoyfilter-loadtest:
	CASE=envoyjwtfilter; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	@echo ""
	@echo "**************************************"
	@echo "* Loadtest result is printed to html *"
	@echo "**************************************"
	@echo ""

run-athenz-envoywebhook-loadtest:
	accesstoken=$$(kubectl -n athenz exec -it deployment/athenz-cli -c athenz-cli -- /bin/sh -c "curl -s -H\"X-Athenz-Domain: athenz\" -H\"X-Athenz-Role: envoyclients\" https://client.athenz.svc.cluster.local/tokensidecar | jq -r .accesstoken" | xargs echo -n); \
	CASE=envoywebhook; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://authzwebhook.athenz.svc.cluster.local/jwtauthn\" | vegeta attack -header \"Authorization: Bearer $${accesstoken}\" -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	@echo ""
	@echo "**************************************"
	@echo "**  Loadtest completed successfully **"
	@echo "**************************************"
	@echo ""

report-athenz-envoywebhook-loadtest:
	CASE=envoywebhook; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	@echo ""
	@echo "**************************************"
	@echo "* Loadtest result is printed to html *"
	@echo "**************************************"
	@echo ""

run-athenz-authzproxy-loadtest:
	accesstoken=$$(kubectl -n athenz exec -it deployment/athenz-cli -c athenz-cli -- /bin/sh -c "curl -s -H\"X-Athenz-Domain: athenz\" -H\"X-Athenz-Role: authorization-proxy-clients\" https://client.athenz.svc.cluster.local/tokensidecar | jq -r .accesstoken" | xargs echo -n); \
	CASE=authzproxy; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://$$CASE.athenz.svc.cluster.local/server/test\" | vegeta attack -header \"Authorization: Bearer $${accesstoken}\" -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	@echo ""
	@echo "**************************************"
	@echo "**  Loadtest completed successfully **"
	@echo "**************************************"
	@echo ""

report-athenz-authzproxy-loadtest:
	CASE=authzproxy; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	@echo ""
	@echo "**************************************"
	@echo "* Loadtest result is printed to html *"
	@echo "**************************************"
	@echo ""

run-athenz-echoserver-loadtest:
	CASE=echoserver.client; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://client.athenz.svc.cluster.local/echoserver\" | vegeta attack -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	CASE=echoserver.authorizer; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://authorizer.athenz.svc.cluster.local/echoserver\" | vegeta attack -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	CASE=echoserver.authzenvoy; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://authzenvoy.athenz.svc.cluster.local/echoserver\" | vegeta attack -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	@echo ""
	@echo "**************************************"
	@echo "**  Loadtest completed successfully **"
	@echo "**************************************"
	@echo ""

report-athenz-echoserver-loadtest:
	CASE=echoserver.client; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	CASE=echoserver.authorizer; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	CASE=echoserver.authzenvoy; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	@echo ""
	@echo "**************************************"
	@echo "* Loadtest result is printed to html *"
	@echo "**************************************"
	@echo ""

run-athenz-loadtest:
	CASE=zms; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://client.athenz.svc.cluster.local/zms/v1/domain/sys.auth/service\" | vegeta attack -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	CASE=zts; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "echo \"GET https://client.athenz.svc.cluster.local/zts/v1/domain/sys.auth/service\" | vegeta attack -workers=100 -rate=100 -duration=30s -keepalive false | tee /data/$$CASE.bin | vegeta report"
	@echo ""
	@echo "**************************************"
	@echo "**  Loadtest completed successfully **"
	@echo "**************************************"
	@echo ""

report-athenz-loadtest:
	CASE=zms; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	CASE=zts; kubectl -n athenz exec deployment/vegeta -- /bin/sh -c "cat /data/$$CASE.bin | vegeta report -reporter=plot" > ../../$$CASE.html
	@echo ""
	@echo "**************************************"
	@echo "* Loadtest result is printed to html *"
	@echo "**************************************"
	@echo ""
