# Kept as a Dockerfile so that Dependabot can propose new ZAP versions.
FROM zaproxy/zap-stable:2.17.1@sha256:d0fa70b1d435b883ed66ab97f8b50a5406dc75e9fbaeef80a8884293c8f9437c
COPY rules.tsv /zap/rules.tsv
USER root
# ZAP writes its reports here, as the user it runs as.
RUN mkdir -p /zap/wrk && chown 1000:1000 /zap/wrk
USER 1000
