#!/bin/sh
# Sourced by entrypoint.sh (EPMHLM-624, spec 007, Requirement 3). Logs whether the host kernel and the crypto policy inside the
# container are in FIPS mode, and exits 1 when HLM_REQUIRE_FIPS=true and either is not.
# Both facts are needed: a UBI container on a FIPS host can have the kernel flag set and still carry the image's own
# DEFAULT crypto policy, unless the container runtime passes the host policy in.
kernel=$(cat /proc/sys/crypto/fips_enabled 2>/dev/null || echo absent)
policy=$(awk '!/^#/ && NF {print $1; exit}' /etc/crypto-policies/config 2>/dev/null || echo absent)
echo "FIPS mode: kernel=$kernel policy=$policy required=${HLM_REQUIRE_FIPS:-false}"
if [ "${HLM_REQUIRE_FIPS:-false}" = "true" ]; then
  [ "$kernel" = "1" ]  || { echo "FIPS mode required but the host kernel is not in FIPS mode (fips_enabled=$kernel)" >&2; exit 1; }
  case "$policy" in FIPS*) ;; *) echo "FIPS mode required but the crypto policy in this container is '$policy', not FIPS" >&2; exit 1;; esac
fi
