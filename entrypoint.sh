#!/bin/sh
# Entrypoint of the Healenium Java images (EPMHLM-624, spec 007). The same file is used in hlm-backend, hlm-ai,
# hlm-playwright-proxy and hlm-iam: FIPS-mode check, optional private CA bundle, then the application.
set -eu

. /fips-check.sh

# What the JVM itself reports. Under Red Hat's FIPS automation the NSS PKCS11 provider is first; only logged.
echo "JVM first provider: $(java -XshowSettings:security:providers -version 2>&1 | awk '/Provider name:/ {print $3; exit}')"

# Private certificate authority (Requirement 8): when PEM files are mounted, build a trust store from the system
# list plus those files and make it the JVM default, so every outbound TLS client trusts them. Nothing is switched
# off. The password protects only public certificates; it is visible in the process arguments.
ca_dir="${HLM_CA_BUNDLE_DIR:-/etc/hlm/ca}"
if ls "$ca_dir"/*.pem >/dev/null 2>&1; then
  ts=/tmp/hlm-truststore.p12
  pw=$(head -c 24 /dev/urandom | base64)
  rm -f "$ts"
  # keytool lists every imported certificate on stderr; show its output only when it fails.
  kt() { out=$(keytool "$@" 2>&1) || { echo "$out" >&2; echo "keytool failed while building the trust store from $ca_dir" >&2; exit 1; }; }
  kt -importkeystore -srckeystore /etc/pki/java/cacerts -destkeystore "$ts" -deststoretype PKCS12 \
     -srcstorepass changeit -deststorepass "$pw" -noprompt
  for f in "$ca_dir"/*.pem; do
    kt -importcert -alias "hlm-$(basename "$f")" -file "$f" -keystore "$ts" -storepass "$pw" -noprompt
  done
  echo "Private CA bundle: $(ls "$ca_dir"/*.pem | wc -l | tr -d ' ') file(s) from $ca_dir added to the JVM trust store"
  JAVA_OPTIONS="${JAVA_OPTIONS:-} -Djavax.net.ssl.trustStore=$ts -Djavax.net.ssl.trustStorePassword=$pw"
fi

# JAVA_OPTIONS stays unquoted on purpose: it holds several options.
exec java -XX:+UseG1GC -XX:MaxRAMPercentage=75.0 ${JAVA_OPTIONS:-} -jar /app/app.jar
