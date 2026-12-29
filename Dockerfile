# Red Hat UBI 9 with OpenJDK 21, pinned by digest (EPMHLM-624, spec 007, Requirement 2). The digest is the multi-architecture index of
# registry.access.redhat.com/ubi9/openjdk-21-runtime (RHEL 9.9, read 2026-12-17). Do not run `microdnf update` here: the
# crypto package versions in fips-packages.txt are the ones named in the documentation. To take a newer base, change the
# digest and fips-packages.txt together.
FROM registry.access.redhat.com/ubi9/openjdk-21-runtime@sha256:1b6aaa0c6a87d0edf75abdb4f57f52d49b3cd2a82bc23578323bec3c51aac1fe

USER root

# The build fails if an installed crypto package is not the version fips-packages.txt names. (The base has no diff.)
COPY fips-packages.txt /fips-packages.txt
RUN installed="$(rpm -q --qf '%{NAME}-%{VERSION}-%{RELEASE}\n' $(sed 's/-[^-]*-[^-]*$//' /fips-packages.txt) | sort)"; \
    expected="$(sort /fips-packages.txt)"; \
    [ "$installed" = "$expected" ] || { printf 'crypto packages differ from fips-packages.txt\ninstalled:\n%s\nexpected:\n%s\n' "$installed" "$expected" >&2; exit 1; }

COPY --chmod=755 fips-check.sh entrypoint.sh /
# Created here because COPY --chmod would give an implicitly created /app the mode 644, which cannot be entered.
RUN mkdir -m 755 /app
COPY --chmod=644 build/libs/healenium-backend-*.jar /app/app.jar

# The service logs to ./logs and writes screenshots to /screenshots, which are the chart's volume mounts. The working
# directory is / (the Alpine image had none set, the Red Hat base sets its own), so ./logs is /logs. The directories
# belong to group 0 and are group-writable, so uid 10001 can write there with or without a mounted volume.
WORKDIR /
RUN mkdir -p /logs /screenshots && chown 10001:0 /logs /screenshots && chmod g+rwX /logs /screenshots

USER 10001
ENTRYPOINT ["/entrypoint.sh"]
